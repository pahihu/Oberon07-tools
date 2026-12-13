"""Verify the native desktop, writable disk and self-compiled compiler."""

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

SYSTEM_PROBE = """MODULE System;
  IMPORT SYSTEM, Files, Texts, Oberon, ORP, Modules, Kernel;
  VAR T: Texts.Text;

  PROCEDURE Print(ch: INTEGER);
  BEGIN SYSTEM.PUT(0E0000000H, ch)
  END Print;

  PROCEDURE WriteFile;
    VAR f: Files.File; rider: Files.Rider; i, status: INTEGER; byte: BYTE;
  BEGIN
    f := Files.New("BootWrite"); Files.Set(rider, f, 0);
    FOR i := 0 TO 69999 DO Files.WriteByte(rider, i MOD 251) END;
    Files.Register(f); Files.Close(f);
    Files.Rename("BootWrite", "BootSaved", status); ASSERT(status = 0);
    f := NIL; Kernel.Collect;
    f := Files.Old("BootSaved"); ASSERT(f # NIL); ASSERT(Files.Length(f) = 70000);
    Files.Set(rider, f, 65536); Files.ReadByte(rider, byte); ASSERT(byte = 65536 MOD 251);
    Files.Set(rider, f, 69999); Files.ReadByte(rider, byte); ASSERT(byte = 69999 MOD 251);
    f := Files.New("BootDelete"); Files.Register(f);
    Files.Delete("BootDelete", status); ASSERT(status = 0); ASSERT(Files.Old("BootDelete") = NIL)
  END WriteFile;

  PROCEDURE Compile(name: ARRAY OF CHAR);
    VAR reader: Texts.Reader; ch: CHAR; ok: BOOLEAN;
  BEGIN
    ok := ORP.CompileFile(name, FALSE);
    IF ~ok THEN
      Texts.OpenReader(reader, T, 0); Texts.Read(reader, ch);
      WHILE ~reader.eot DO
        IF ch = 0DX THEN ch := 0AX END;
        Print(ORD(ch)); Texts.Read(reader, ch)
      END
    END;
    ASSERT(ok)
  END Compile;

  PROCEDURE Start*;
    VAR status: INTEGER;
  BEGIN
    Kernel.Collect;
    status := Modules.Run("Large", "Run"); ASSERT(status = 0);
    status := Modules.Run("Large", "Fail"); ASSERT(status = 10);
    Kernel.Collect;
    status := Modules.Run("Large", "Run"); ASSERT(status = 0);
    WriteFile;
    NEW(T); Texts.Open(T, ""); Oberon.OpenLog(T);
    Compile("Thumb.Mod"); Compile("ORS.Mod"); Compile("ORB.Mod");
    Compile("ORG.Mod"); Compile("ORP.Mod");
    Print(79); Print(75); Print(10)
  END Start;
END System.
"""

COMPILER_MODULES = ("Thumb", "ORS", "ORB", "ORG", "ORP")


def boot(emu, ipl, disk):
    return subprocess.run([emu, "-g", "1024x768", "-h", disk, ipl],
                          stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True, timeout=150).stdout


def remove(disk, name):
    with disk.open("r+b") as image:
        fs = Volume(image)
        fs.remove(name)
        fs.write_tree()


def main():
    emu, firmware, base, *compiler = sys.argv[1:]
    ipl = Path(firmware).resolve()
    core = ipl.parent
    assert list(load_modules(core, ["Modules"])) == ["Kernel", "FileDir", "Files", "Modules"]
    with tempfile.TemporaryDirectory() as work:
        directory = Path(work)
        disk = directory / "check.img"
        shutil.copyfile(core.parent / "NativeM0.img", disk)
        with disk.open("rb") as image:
            fs = Volume(image)
            files = fs.entries
            assert b"Modules.bin" in files
            assert all(name in files for name in (b"System.rm0", b"Input.rm0", b"ORP.rm0"))
            assert not any(name.lower().endswith((b".rsc", b".sm0", b".smb"))
                           for name in files)
            source = fs.read_file(b"Sierpinski.Mod")
            original = (core.parent.parent / "../PO2013/Sierpinski.Mod.txt").read_bytes()
            assert source.splitlines() == original.splitlines()
            assert source.count(b"\r\n") == len(original.splitlines())
            compiler_sectors = {name: files[f"{name}.rm0".encode()]
                                for name in COMPILER_MODULES}

        for name in ("Modules", "Kernel", "Files", "Texts", "Oberon", "ORP"):
            shutil.copyfile(core / f"{name}.m0s", directory / f"{name}.m0s")
        (directory / "Large.Mod").write_text(LARGE, encoding="ascii")
        (directory / "System.Mod").write_text(SYSTEM_PROBE, encoding="ascii")
        subprocess.run(compiler, cwd=directory, input="Large.Mod\nSystem.Mod\n",
                       check=True, timeout=30, text=True)
        large = directory / "Large.rm0"
        assert large.stat().st_size > 64 * 1024
        install(Path(base), disk, [large, directory / "System.rm0"], native_only=True)
        result = boot(emu, ipl, disk)
        assert "Cortex-M0 trap 7 at source position" in result and "\nOK\n" in result, result
        with disk.open("rb") as image:
            fs = Volume(image)
            assert fs.read_file(b"BootSaved") == bytes(i % 251 for i in range(70000))
            assert b"BootWrite" not in fs.entries and b"BootDelete" not in fs.entries
            for name in COMPILER_MODULES:
                assert fs.entries[f"{name}.rm0".encode()] != compiler_sectors[name], name
                for suffix in (".rm0", ".m0s"):
                    artifact = name + suffix
                    assert fs.read_file(artifact.encode()) == (core / artifact).read_bytes(), artifact
        print("Native writes, nested trap recovery, and byte-identical compiler self-build PASS")

        # Restore the desktop entry module and actually boot the rebuilt compiler.
        install(Path(base), disk, [core / "System.rm0"], native_only=True)
        subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("disk-boot.py")),
                        emu, str(ipl), base, str(disk)], check=True)
        remove(disk, b"Input.rm0")
        result = boot(emu, ipl, disk)
        assert "native startup failed" in result, result
        remove(disk, b"Modules.bin")
        result = boot(emu, ipl, disk)
        assert "Missing Modules.bin" in result, result
    print("Prelinked native desktop and on-demand .rm0 loader PASS")


if __name__ == "__main__":
    main()
