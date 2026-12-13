"""Host static linker for POM0 version 2 objects.

Like ORL, walk the imports before the importer, verify interface keys, and
lay out the module data, code and entry tables. Emit Cortex-M0 assembly so
GNU ld can place the linked modules alongside the ROM-facing core.
"""

import argparse
import io
import re
import struct
from dataclasses import dataclass
from pathlib import Path

STATIC_BASE, IMPORTED_DATA, PROCEDURE_ADDRESS, IMPORTED_CALL = range(4)


class Reader:
    def __init__(self, path):
        self.data = path.read_bytes()
        self.pos = 0

    def take(self, count):
        end = self.pos + count
        if end > len(self.data):
            raise ValueError("truncated object")
        result = self.data[self.pos:end]
        self.pos = end
        return result

    def word(self):
        return struct.unpack("<I", self.take(4))[0]

    def words(self, count):
        return list(struct.unpack(f"<{count}I", self.take(4 * count)))

    def name(self):
        end = self.data.find(b"\0", self.pos, self.pos + 32)
        if end < 0:
            raise ValueError("unterminated identifier")
        name = self.take(end - self.pos + 1)[:-1].decode("ascii")
        if name and not re.fullmatch(r"[a-zA-Z][a-zA-Z0-9]*", name):
            raise ValueError(f"invalid identifier {name}")
        return name

    def named_words(self):
        items = []
        while name := self.name():
            items.append((name, self.word()))
        return items


@dataclass
class Module:
    name: str
    key: int
    imports: list
    descriptors: list
    variables: int
    strings: bytes
    code: list
    commands: list
    entries: list
    code_fix: int
    type_fix: list
    body: int

    @property
    def data_size(self):
        return 4 * len(self.descriptors) + self.variables + len(self.strings)

    @property
    def label(self):
        return ".Lrm0_" + self.name

    def code_address(self, offset):
        if offset % 4 or offset // 4 >= len(self.code):
            raise ValueError(f"{self.name}: invalid code offset")
        return f"{self.label}_code+{offset // 2}"


def read_object(directory, name):
    if not re.fullmatch(r"[a-zA-Z][a-zA-Z0-9]{0,26}", name):
        raise ValueError(f"invalid module name {name}")
    r = Reader(directory / (name + ".rm0"))
    if r.take(4) != b"POM0" or r.name() != name:
        raise ValueError("wrong object signature or module name")
    key = r.word()
    if r.take(1) != b"\x02":
        raise ValueError("the static linker requires version 2 objects")
    r.word()  # Legacy size estimate.
    imports = r.named_words()
    descriptor_size = r.word()
    if descriptor_size % 4:
        raise ValueError("misaligned type descriptor section")
    descriptors = r.words(descriptor_size // 4)
    variables = r.word()
    strings = r.take(r.word())
    code = r.words(r.word())
    commands = r.named_words()
    entries = r.words(r.word())
    pointer = r.word()
    while pointer != 0xffffffff:
        if pointer % 4 or pointer >= descriptor_size + variables:
            raise ValueError("invalid static pointer")
        pointer = r.word()
    code_fix = r.word()
    type_fix = [tuple(r.words(3)) for _ in range(r.word())]
    body = r.word()
    mod = Module(name, key, imports, descriptors, variables, strings, code,
                 commands, entries, code_fix, type_fix, body)
    if r.take(1) != b"M" or r.pos != len(r.data) or not entries or entries[0] != body:
        raise ValueError("invalid module trailer")
    if len(imports) > 15 or len(commands) > 64 or not code or len(code) > 30000:
        raise ValueError("object exceeds loader limits")
    if (variables | len(strings)) % 4 or mod.data_size > 256 * 1024:
        raise ValueError("invalid static data size")
    return mod


def load_modules(directory, roots):
    modules = {}
    pending = set()

    def visit(name):
        if name in modules:
            return modules[name]
        if name in pending:
            raise ValueError(f"{name}: cyclic import")
        pending.add(name)
        try:
            mod = read_object(directory, name)
        except (OSError, ValueError) as error:
            raise ValueError(f"{name}: {error}") from error
        for dependency, key in mod.imports:
            if visit(dependency).key != key:
                raise ValueError(f"{name}: wrong interface key for {dependency}")
        modules[name] = mod
        pending.remove(name)
        if len(modules) > 55:
            raise ValueError("more than 55 prelinked modules")
        return mod

    for root in roots:
        visit(root)
    return modules


def resolve(modules, mod, bank, value):
    if bank:
        if bank > len(mod.imports):
            raise ValueError(f"{mod.name}: invalid import number")
        owner = modules[mod.imports[bank - 1][0]]
        if value >= len(owner.entries):
            raise ValueError(f"{mod.name}: invalid export number")
        return owner, owner.entries[value]
    return mod, value


def emit_module(out, modules, mod):
    def line(text):
        print(text, file=out)

    label = mod.label
    data = list(mod.descriptors)
    previous = 0
    for site, bank, value in mod.type_fix:
        owner, value = resolve(modules, mod, bank, value)
        if not previous < site < len(data) or data[site] != 0:
            raise ValueError(f"{mod.name}: invalid type relocation site")
        if value % 4 or value // 4 >= len(owner.descriptors):
            raise ValueError(f"{mod.name}: invalid type relocation target")
        data[site] = f"{owner.label}_data+{value}"
        previous = site

    line('.section .data.po_linked,"aw"')
    line(".balign 4")
    line(f"{label}_data:")
    for value in data:
        line(f"    .word {value}")
    if mod.variables:
        line(f"    .zero {mod.variables}")
    for offset in range(0, len(mod.strings), 32):
        line("    .byte " + ", ".join(map(str, mod.strings[offset:offset+32])))
    if not mod.data_size:
        line("    .zero 4")

    fixes = {}
    site = mod.code_fix
    while site:
        if site >= len(mod.code) - 1:
            raise ValueError(f"{mod.name}: invalid code relocation site")
        marker, target = mod.code[site:site+2]
        previous, bank, kind = marker & 0xffff, (marker >> 16) & 15, marker >> 20
        owner, value = resolve(modules, mod, bank, target)
        if previous >= site or kind > IMPORTED_CALL:
            raise ValueError(f"{mod.name}: invalid code relocation")
        if kind == STATIC_BASE:
            if bank or value:
                raise ValueError(f"{mod.name}: invalid static base relocation")
            fixes[site] = f".word {label}_data"
        elif kind == IMPORTED_DATA:
            if not bank or value >= owner.data_size:
                raise ValueError(f"{mod.name}: invalid imported data offset")
            fixes[site] = f".word {owner.label}_data+{value}"
        elif kind == PROCEDURE_ADDRESS:
            fixes[site] = f".word {owner.code_address(value)}+1"
        else:
            fixes[site] = f"bl {owner.code_address(value)}"
        if kind != IMPORTED_CALL and site & 1:
            raise ValueError(f"{mod.name}: misaligned literal")
        if previous == site - 1:
            raise ValueError(f"{mod.name}: overlapping code relocations")
        site = previous

    line('.section .text.po_linked,"ax"')
    line(".balign 4")
    line(f"{label}_code:")
    site = 0
    while site < len(mod.code):
        if site in fixes:
            line(f"    {fixes[site]}")
            site += 2
        else:
            if mod.code[site] > 0xffff:
                raise ValueError(f"{mod.name}: unrelocated code word")
            line(f"    .hword {mod.code[site]}")
            site += 1

    line('.section .rodata.po_linked,"a"')
    line(f'{label}_name: .asciz "{mod.name}"')
    line(".balign 4")
    line(f"{label}_commands:")
    for name, value in mod.commands:
        mod.code_address(value)
        line(f'    .ascii "{name}"')
        line(f"    .zero {32 - len(name)}")
        line(f"    .word {value}")
    line(f"{label}_entries:")
    for entry in mod.entries:
        line(f"    .word {entry}")
    line(f"{label}_imports:")
    slots = list(modules)
    if mod.imports:
        line("    .byte " + ", ".join(str(slots.index(name)) for name, _ in mod.imports))


def link(directory, roots, path):
    modules = load_modules(directory, roots)
    out = io.StringIO()
    print(".syntax unified\n.cpu cortex-m0\n.thumb", file=out)
    for mod in modules.values():
        emit_module(out, modules, mod)
    print(".balign 4\n.global po_linked_count\npo_linked_count:", file=out)
    print(f"    .word {len(modules)}", file=out)
    print(".global po_linked_modules\npo_linked_modules:", file=out)
    for mod in modules.values():
        label = mod.label
        mod.code_address(mod.body)
        fields = [f"{label}_name", mod.key, mod.body, len(mod.code), mod.data_size,
                  4 * len(mod.descriptors), len(mod.entries), len(mod.commands),
                  len(mod.imports), f"{label}_data", f"{label}_code",
                  f"{label}_entries", f"{label}_commands", f"{label}_imports"]
        print("    .word " + ", ".join(map(str, fields)), file=out)
    path.write_text(out.getvalue(), encoding="ascii")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("modules", nargs="+")
    args = parser.parse_args()
    try:
        link(args.directory, args.modules, args.output)
    except (OSError, ValueError) as error:
        parser.exit(1, f"ORL-M0: {error}\n")
