"""Install Modules.bin and desktop objects in a compact Project Oberon volume."""

import argparse
import shutil
import struct
import tempfile
from pathlib import Path

from mkdisk import create_disk

SECTOR = 1024
DIR = 0x9B1EA38D
FILE = 0x9BA71D86
WORD = struct.Struct("<I")
ENTRY = struct.Struct("<32sII")
PAGE = struct.Struct("<III")


class Node:
    def __init__(self, rows=(), children=()):
        self.rows = list(rows)
        self.children = list(children)

    def insert(self, row):
        name, _ = row
        index = 0
        while index < len(self.rows) and self.rows[index][0] < name:
            index += 1
        if self.children:
            split = self.children[index].insert(row)
            if split:
                median, right = split
                self.rows.insert(index, median)
                self.children.insert(index + 1, right)
        else:
            self.rows.insert(index, row)
        if len(self.rows) == 25:
            right = Node(self.rows[13:], self.children[13:])
            median = self.rows[12]
            del self.rows[12:]
            del self.children[13:]
            return median, right
        return None


class Volume:
    def __init__(self, disk):
        self.disk = disk
        self.entries = {}
        self.used = set(range(64))
        self.old_directory = set()
        self.read_directory(29)
        for header in self.entries.values():
            self.used.update(self.file_sectors(header))
        self.hint = 64

    def read(self, adr):
        if adr <= 0 or adr % 29 or adr // 29 >= 65536:
            raise ValueError(f"invalid Oberon sector address {adr}")
        self.disk.seek(adr // 29 * SECTOR)
        block = self.disk.read(SECTOR)
        if len(block) != SECTOR:
            raise ValueError("short Oberon sector")
        return block

    def write(self, adr, block):
        self.disk.seek(adr // 29 * SECTOR)
        self.disk.write(block.ljust(SECTOR, b"\0"))

    def read_directory(self, adr):
        if adr in self.old_directory:
            raise ValueError("cyclic Oberon directory")
        self.old_directory.add(adr)
        block = self.read(adr)
        magic, count, left = PAGE.unpack_from(block)
        if magic != DIR or count > 24:
            raise ValueError("invalid Oberon directory page")
        if left:
            self.read_directory(left)
        for index in range(count):
            name, header, right = ENTRY.unpack_from(block, 64 + index * ENTRY.size)
            self.entries[name.rstrip(b"\0")] = header
            if right:
                self.read_directory(right)

    def file_blocks(self, adr):
        header = struct.unpack("<256I", self.read(adr))
        if header[0] != FILE or header[9] >= 64 + 12 * 256 or header[24] != adr:
            raise ValueError(f"invalid Oberon file header at {adr}")
        n = header[9] + 1
        sectors = list(header[24:24 + min(n, 64)])
        indexes = []
        for page in range((max(0, n - 64) + 255) // 256):
            extension = header[12 + page]
            remaining = min(256, n - 64 - page * 256)
            sectors.extend(struct.unpack("<256I", self.read(extension))[:remaining])
            indexes.append(extension)
        return header, sectors, indexes

    def file_sectors(self, adr):
        _, sectors, indexes = self.file_blocks(adr)
        return [s // 29 for s in sectors + indexes]

    def read_file(self, name):
        header, sectors, _ = self.file_blocks(self.entries[name])
        body = b"".join(self.read(adr) for adr in sectors)
        return body[352:header[9] * SECTOR + header[10]]

    def allocate(self):
        while self.hint in self.used:
            self.hint += 1
        if self.hint >= 65536:
            raise ValueError("Project Oberon disk is full")
        self.used.add(self.hint)
        return 29 * self.hint

    def put(self, path):
        name = path.name.encode("ascii")
        if not 0 < len(name) < 32:
            raise ValueError(f"invalid file name {path.name}")
        previous = self.entries.get(name)
        if previous:
            self.used.difference_update(s for s in self.file_sectors(previous) if s >= 64)
            self.hint = 64
        data = bytes(352) + path.read_bytes()
        count = (len(data) + SECTOR - 1) // SECTOR
        if count > 64 + 12 * 256:
            raise ValueError(f"file too large: {path.name}")
        blocks = [self.allocate() for _ in range(count)]
        header = bytearray(data[:SECTOR])
        struct.pack_into("<I32sIII", header, 0, FILE, name, count - 1,
                         len(data) - (count - 1) * SECTOR, 0)
        for i, block in enumerate(blocks[:64]):
            WORD.pack_into(header, 96 + 4*i, block)
        for page, start in enumerate(range(64, count, 256)):
            addresses = blocks[start:start + 256]
            extension = self.allocate()
            WORD.pack_into(header, 48 + 4*page, extension)
            self.write(extension, struct.pack(f"<{len(addresses)}I", *addresses))
        self.write(blocks[0], header)
        for i, block in enumerate(blocks[1:], 1):
            self.write(block, data[i * SECTOR:(i + 1) * SECTOR])
        self.entries[name] = blocks[0]

    def remove(self, name):
        header = self.entries.pop(name)
        self.used.difference_update(s for s in self.file_sectors(header) if s >= 64)
        self.hint = 64

    def write_tree(self):
        tree = Node()
        for row in sorted(self.entries.items()):
            split = tree.insert(row)
            if split:
                median, right = split
                tree = Node([median], [tree, right])
        self.write_node(tree, 29)

    def write_node(self, node, address):
        children = [self.allocate() for _ in node.children] or [0] * (len(node.rows) + 1)
        block = bytearray(SECTOR)
        PAGE.pack_into(block, 0, DIR, len(node.rows), children[0])
        for i, (name, header) in enumerate(node.rows):
            ENTRY.pack_into(block, 64 + i * ENTRY.size, name, header, children[i + 1])
        self.write(address, block)
        for child, sector in zip(node.children, children):
            self.write_node(child, sector)


def install(source, destination, files, native_only=False):
    with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
        volume = Path(temp) / "volume.img"
        if destination.exists():
            shutil.copyfile(destination, volume)
        else:
            create_disk(source, volume)
        with volume.open("r+b") as disk:
            fs = Volume(disk)
            if native_only:
                # The base image comes from RISC5. Keep source, fonts and
                # documents, and remove modules for the other object formats.
                for name in list(fs.entries):
                    if name.lower().endswith((b".rsc", b".sm0", b".smb")):
                        fs.remove(name)
            for path in files:
                fs.put(path)
            fs.write_tree()
        volume.replace(destination)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native-only", action="store_true")
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("files", nargs="+", type=Path)
    args = parser.parse_args()
    install(args.source, args.destination, args.files, args.native_only)
