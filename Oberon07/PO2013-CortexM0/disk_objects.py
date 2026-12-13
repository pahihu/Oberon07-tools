"""Pack ARM ELF relocations into the disk module format read by system_loader.c."""

import hashlib
import re
import struct
import sys
from pathlib import Path

CORE = set("Kernel FileDir Files ModuleInfo Modules Native".split())
READ = struct.Struct("<IIIIIIIIII")
SYMBOL = struct.Struct("<IIIBBH")
REL = struct.Struct("<II")
ABS32, THM_CALL = 2, 10


def name_at(strings, start):
    return strings[start:strings.index(0, start)].decode("ascii")


class Object:
    def __init__(self, path):
        data = path.read_bytes()
        if data[:6] != b"\x7fELF\x01\x01" or struct.unpack_from("<HH", data, 16) != (1, 40):
            raise ValueError(f"{path}: expected little-endian ARM ELF32 relocatable object")
        off = struct.unpack_from("<I", data, 32)[0]
        stride, count = struct.unpack_from("<HH", data, 46)
        sections = [READ.unpack_from(data, off + i * stride) for i in range(count)]
        self.payload = bytearray()
        self.addresses = {}
        self.relocations = []

        def contents(section):
            return data[section[4]:section[4] + section[5]]

        for index, section in enumerate(sections):
            _, kind, flags, _, _, size, _, _, align, _ = section
            if flags & 2 and kind in (1, 8):  # allocated PROGBITS or NOBITS
                if align > 16:
                    raise ValueError(f"{path}: unsupported alignment {align}")
                padding = -len(self.payload) % max(align, 1)
                self.payload.extend(bytes(padding))
                self.addresses[index] = len(self.payload)
                self.payload.extend(contents(section) if kind == 1 else bytes(size))
        table = next(s for s in sections if s[1] == 2)
        strings = contents(sections[table[6]])
        self.symbols = [(name_at(strings, n), val, info, index)
                        for n, val, _, info, _, index in SYMBOL.iter_unpack(contents(table))]
        self.definitions = {n: (val, index) for n, val, info, index in self.symbols
                            if info >> 4 and index in self.addresses}
        for section in sections:
            if section[1] != 9 or section[7] not in self.addresses:
                continue
            base = self.addresses[section[7]]
            for offset, tag in REL.iter_unpack(contents(section)):
                kind = tag & 255
                if kind not in (ABS32, THM_CALL):
                    raise ValueError(f"{path}: unsupported ARM relocation {kind}")
                self.relocations.append((base + offset, kind, self.symbols[tag >> 8]))

    def address(self, name):
        value, index = self.definitions[name]
        return self.addresses[index] + value


def label(name):
    value = name.encode("ascii")
    if len(value) >= 32:
        raise ValueError(f"module/command name too long: {name}")
    return value.ljust(32, b"\0")


def commands(build):
    # ORPC already computes the complete command catalog. Use that metadata
    # without linking its generated static catalog or application's main.
    source = (build / "PO2013M0.c").read_text()
    table = re.findall(r'\{"(\w+)", (O_\w+)\}', source)
    result = {}
    for module, first, last in re.findall(
            r'\.f_name = "(\w+)".*?\.f_cmd = (\d+), \.f_ent = (\d+)', source):
        result[module] = table[int(first):int(last)]
    if not result or "System" not in result:
        raise ValueError("ORPC command catalog missing")
    return result


def pack(build, objects_dir):
    catalog = commands(build)
    desktop = {name: Object(build / ("OberonDisk.o" if name == "Oberon" else f"{name}.o")) for name in catalog
               if name not in CORE and name != "PO2013M0"}
    owners = {symbol: module for module, obj in desktop.items() for symbol in obj.definitions}
    references = sorted({sym[0] for obj in desktop.values() for _, _, sym in obj.relocations
                         if sym[3] == 0})
    slots = {name: index for index, name in enumerate(references)}
    fingerprint = hashlib.sha256()
    for name in sorted(catalog):
        path = build / f"{name}.csmb"
        fingerprint.update(name.encode() + b"\0")
        if path.exists():
            fingerprint.update(path.read_bytes())
        if name in desktop:
            fingerprint.update(desktop[name].payload)
    for name in references:
        fingerprint.update(name.encode() + b"\0")
        fingerprint.update(owners.get(name, "").encode() + b"\0")
    key = struct.unpack_from("<I", fingerprint.digest())[0]

    objects_dir.mkdir(exist_ok=True)
    for previous in objects_dir.glob("*.sm0"):
        if previous.stem not in desktop:
            previous.unlink()
    for name, obj in desktop.items():
        imports = {}
        fixes = []
        for offset, kind, (symbol, value, _, index) in obj.relocations:
            if index == 0:
                target = imports.setdefault(symbol, len(imports))
                kind |= 0x100
            elif index in obj.addresses:
                target = obj.addresses[index] + value
            else:
                raise ValueError(f"{name}: relocation into a non-loadable section")
            fixes.append(struct.pack("<III", offset, kind, target))
        exports = [(slots[s], obj.address(s)) for s in obj.definitions if s in slots]
        entries = catalog[name]
        header = struct.pack("<4s7I", b"POS0", key, len(obj.payload),
                             obj.address(f"O_{name}__init"), len(imports), len(exports),
                             len(fixes), len(entries))
        with (objects_dir / f"{name}.sm0").open("wb") as file:
            file.write(header)
            file.write(obj.payload)
            for imp in imports:
                file.write(label(owners.get(imp, "")))
                file.write(struct.pack("<I", slots[imp]))
            for slot, offset in exports:
                file.write(struct.pack("<II", slot, offset))
            file.writelines(fixes)
            for command, symbol in entries:
                file.write(label(command))
                file.write(struct.pack("<I", obj.address(symbol)))

    core = [name for name in references if name not in owners]
    with (build / "core_exports.c").open("w") as out:
        out.write('#include "system_loader.h"\n')
        for index, name in enumerate(core):
            out.write(f'extern const char export_{index}[] __asm__("{name}");\n')
        out.write(f"const unsigned po_system_key = 0x{key:08x}, po_symbol_count = {len(slots)};\n")
        out.write("const struct CoreSymbol po_core_exports[] = {\n")
        for index, name in enumerate(core):
            out.write(f"    {{{slots[name]}, (uintptr_t)export_{index}}},\n")
        out.write("    {0, 0}\n};\n")


if __name__ == "__main__":
    pack(*(Path(arg) for arg in sys.argv[1:]))
