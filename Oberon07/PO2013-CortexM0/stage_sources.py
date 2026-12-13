"""Stage Project Oberon module sources for both compilation and the disk image."""

import sys
from pathlib import Path


def stage(destination, sources):
    for source in sources:
        content = source.read_bytes()
        # The editor uses CR to delimit lines in plain ASCII text.
        if content.isascii() and b"\0" not in content:
            content = content.replace(b"\r\n", b"\n").replace(b"\r", b"\n")
            if content and not content.endswith(b"\n"):
                content += b"\n"
            content = content.replace(b"\n", b"\r\n")
        name = source.stem if source.suffix == ".txt" else source.name
        (destination / name).write_bytes(content)


if __name__ == "__main__":
    destination, *sources = map(Path, sys.argv[1:])
    stage(destination, sources)
