"""Check the filesystem, prelinked core and dynamic native boot path."""

import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from install_disk import Volume, install
from orl_m0 import load_modules


LARGE = """MODULE Large;
  TYPE Ref = POINTER TO Data; Data = RECORD i: INTEGER END;
  VAR roots: ARRAY 18000 OF Ref;
  PROCEDURE Run*;
  BEGIN NEW(roots[17999]); roots[17999].i := 42; ASSERT(roots[17999].i = 42)
  END Run;
  PROCEDURE Fail*;
  BEGIN ASSERT(FALSE)
  END Fail;
END Large.
"""

BOOT_PROBE = """MODULE NativeBoot;
  IMPORT SYSTEM, Input, Modules;

  PROCEDURE Run*;
    VAR keys: SET; x, y, status: INTEGER;
  BEGIN
    status := Modules.Run("Large", "Run"); ASSERT(status = 0);
    status := Modules.Run("Large", "Fail"); ASSERT(status = 10);
    status := Modules.Run("Large", "Run"); ASSERT(status = 0);
    Input.SetMouseLimits(1024, 768); Input.Mouse(keys, x, y);
    ASSERT((x >= 0) & (x < 1024)); ASSERT((y >= 0) & (y < 768));
    SYSTEM.LOG(79); SYSTEM.LOG(75); SYSTEM.LOG(13)
  END Run;
END NativeBoot.
"""


def boot(emu, ipl, disk):
    return subprocess.run([emu, "-g", "1024x768", "-h", disk, ipl],
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True, timeout=30).stdout


def remove(disk, name):
    with disk.open("r+b") as image:
        fs = Volume(image)
        fs.remove(name)
        fs.write_tree()


def main():
    emu, firmware, base, *compiler = sys.argv[1:]
    ipl = Path(firmware)
    core = ipl.parent
    assert list(load_modules(core, ["Modules"])) == ["Kernel", "FileDir", "Files", "Modules"]
    with tempfile.TemporaryDirectory() as work:
        directory = Path(work)
        disk = directory / "check.img"
        shutil.copyfile(core.parent / "NativeM0.img", disk)
        with disk.open("rb") as image:
            files = Volume(image).entries
            assert b"Modules.bin" in files
            assert {name for name in files if name.endswith(b".rm0")} == {
                b"NativeBoot.rm0", b"Input.rm0"
            }
            assert not any(name.lower().endswith((b".rsc", b".sm0", b".smb"))
                           for name in files)
        result = boot(emu, ipl, disk)
        assert result.splitlines()[0] == "OK", result

        for name in ("Modules.m0s", "Input.m0s"):
            shutil.copyfile(core / name, directory / name)
        (directory / "Large.Mod").write_text(LARGE, encoding="ascii")
        (directory / "NativeBoot.Mod").write_text(BOOT_PROBE, encoding="ascii")
        subprocess.run(compiler, cwd=directory, input="Large.Mod\nNativeBoot.Mod\n",
                       check=True, timeout=30, text=True)
        large = directory / "Large.rm0"
        assert large.stat().st_size > 64 * 1024
        install(Path(base), disk, [large, directory / "NativeBoot.rm0"], native_only=True)
        result = boot(emu, ipl, disk)
        assert "Cortex-M0 trap 7 at source position" in result and "\nOK\n" in result, result

        remove(disk, b"Input.rm0")
        result = boot(emu, ipl, disk)
        assert "native startup failed" in result and "\nOK\n" not in result, result
        remove(disk, b"Modules.bin")
        result = boot(emu, ipl, disk)
        assert "Missing Modules.bin" in result, result
    print("Prelinked native core, .rm0-only boot, indirect disk blocks, and nested trap recovery PASS")


if __name__ == "__main__":
    main()
