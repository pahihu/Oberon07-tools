"""Package the ARMv6-M REAL helper and its link-time absolute fixups."""

import os
from pathlib import Path
import struct
import subprocess
import sys


def pack(readelf, elf, payload, output):
    report = subprocess.check_output(
        [readelf, "--relocs", "--wide", elf],
        text=True,
        env={**os.environ, "LC_ALL": "C"},
    )
    code = Path(payload).read_bytes()
    absolute = []
    in_text = False
    for line in report.splitlines():
        if line.startswith("Relocation section "):
            in_text = line.split("'")[1] == ".rel.text"
            continue
        fields = line.split()
        if not in_text or len(fields) < 3 or not fields[2].startswith("R_ARM_"):
            continue
        offset, _, kind, *_ = fields
        if kind == "R_ARM_ABS32":
            offset = int(offset, 16)
            if offset % 4 or offset + 4 > len(code):
                raise ValueError(f"invalid absolute relocation at {offset:#x}")
            address, = struct.unpack_from("<I", code, offset)
            if address >= len(code):
                raise ValueError(f"absolute relocation points outside .text at {offset:#x}")
            absolute.append(offset)
        elif kind not in {"R_ARM_NONE", "R_ARM_THM_CALL", "R_ARM_THM_JUMP11",
                          "R_ARM_THM_JUMP24", "R_ARM_REL32"}:
            raise ValueError(f"unsupported runtime relocation: {kind}")

    if len(set(absolute)) != len(absolute):
        raise ValueError("duplicate runtime relocations")
    offsets = b"".join(struct.pack("<I", off) for off in sorted(absolute))
    Path(output).write_bytes(struct.pack("<4sII", b"O7FR", len(code), len(absolute))
                             + code + offsets)


if __name__ == "__main__":
    pack(*sys.argv[1:])
