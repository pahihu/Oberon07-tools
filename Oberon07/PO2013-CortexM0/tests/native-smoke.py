"""Run the on-disk compiler regression with a fresh Project Oberon volume."""

import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from mkdisk import create_disk
from install_disk import Volume


def build_cross(volume, work, compiler):
    tests = Path(__file__).resolve().parent
    sources = [tests.parent / "Thumb.Mod", tests.parent / "Input.Mod",
               tests / "CrossDep.Mod", tests / "CrossCheck.Mod"]
    for source in sources:
        shutil.copyfile(source, work / source.name)
    subprocess.run(compiler, cwd=work, input="\n".join(s.name for s in sources) + "\n",
                   text=True, timeout=30, check=True)
    objects = sorted(s.with_suffix(ext).name for s in sources for ext in (".rm0", ".m0s"))
    with volume.open("r+b") as image:
        disk = Volume(image)
        for name in [s.name for s in sources] + objects:
            disk.put(work / name)
        disk.write_tree()
    return objects


def check_cross(volume, work, objects):
    with volume.open("rb") as image:
        disk = Volume(image)
        for name in objects:
            header = disk.read(disk.entries[name.encode("ascii")])
            last, end = struct.unpack_from("<II", header, 36)
            assert last < 64, f"{name} exceeds the test's direct sector list"
            body = header
            for i in range(1, last + 1):
                address, = struct.unpack_from("<I", header, 96 + 4*i)
                body += disk.read(address)
            assert body[352:last*1024 + end] == (work / name).read_bytes(), name
    print("Cross compiler and on-disk compiler emitted identical .rm0 and .m0s files")


def main():
    thumbulator, base_image, firmware, *compiler = sys.argv[1:]
    with tempfile.TemporaryDirectory() as directory:
        disk = Path(directory) / "native-test.img"
        create_disk(Path(base_image), disk)
        if compiler:
            objects = build_cross(disk, disk.parent, compiler)
        result = subprocess.run(
            [thumbulator, "-g", "1024x768", "-h", str(disk), firmware],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            timeout=30,
        )
        print(result.stdout, end="")
        result.check_returncode()
        if "Cortex-M0 native compiler and loader PASS" not in result.stdout:
            raise SystemExit("NativeSmoke did not complete")
        if compiler:
            assert "Host-built Thumb, Input and cross-module calls PASS" in result.stdout
            check_cross(disk, disk.parent, objects)


if __name__ == "__main__":
    main()
