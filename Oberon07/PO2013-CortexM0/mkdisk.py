"""Extract the Project Oberon volume from a repository RISC SD image."""

import gzip
import shutil
import struct
import sys
import tempfile
from pathlib import Path

FS_OFFSET = 256 * 1024 * 1024
SECTOR_SIZE = 1024
VOLUME_SIZE = 65536 * SECTOR_SIZE
DIR_MARK = 0x9B1EA38D


def create_disk(source: Path, destination: Path) -> None:
    with gzip.open(source, "rb") as image:
        image.seek(FS_OFFSET)
        start = image.read(2 * SECTOR_SIZE)
        if start[SECTOR_SIZE:SECTOR_SIZE + 4] != struct.pack("<I", DIR_MARK):
            raise ValueError(f"{source} has no Project Oberon directory at the expected offset")

        with tempfile.TemporaryDirectory(dir=destination.parent) as directory:
            temporary = Path(directory) / "volume.img"
            with temporary.open("wb") as disk:
                disk.write(start)
                shutil.copyfileobj(image, disk)
                if disk.tell() > VOLUME_SIZE:
                    raise ValueError(f"{source} contains more than 64 MiB after the filesystem offset")
                disk.truncate(VOLUME_SIZE)

            # Publish only if the destination does not exist.
            destination.hardlink_to(temporary)


if __name__ == "__main__":
    create_disk(Path(sys.argv[1]), Path(sys.argv[2]))
