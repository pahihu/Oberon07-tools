"""Exercise the real IPL, desktop module loader and disk compiler on X11."""

import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from install_disk import Volume, install
from mkdisk import create_disk

SOURCE = """MODULE GuiHello;
IMPORT SYSTEM;
PROCEDURE Greet*;
BEGIN SYSTEM.LOG(79); SYSTEM.LOG(75); SYSTEM.LOG(13);
SYSTEM.PUT(0E0000000H, 90)
END Greet;
END GuiHello.

ORP.Compile New.Text
GuiHello.Greet
"""

NATIVE_SOURCE = SOURCE.replace("IMPORT SYSTEM;", "IMPORT SYSTEM, Modules;").replace(
    "BEGIN SYSTEM.LOG(79);",
    'VAR status: INTEGER;\nBEGIN status := Modules.Run("Stars", "Open");\n'
    "ASSERT(status = 0); SYSTEM.LOG(79);",
)


def xdo(*args):
    return subprocess.check_output(["xdotool", *map(str, args)], text=True, timeout=8)


def window_for(guest):
    for _ in range(60):
        if guest.poll() is not None:
            raise RuntimeError("Thumbulator exited before the desktop opened")
        result = subprocess.run(["xdotool", "search", "--onlyvisible", "--name", "^Thumbulator$"],
                                stdout=subprocess.PIPE, text=True, timeout=2, check=False)
        windows = result.stdout.split()
        if len(windows) == 1:
            xdo("windowfocus", windows[0])
            return windows[0]
        time.sleep(0.1)
    raise RuntimeError("Expected one Thumbulator window on the test display")


def click(window, x, y, button):
    xdo("mousemove", "--window", window, x, y, "click", "--delay", 1, button)
    time.sleep(0.35)


def desktop(emu, ipl, disk, directory, compile_source, native):
    log = directory / "console.txt"
    with log.open("wb") as output:
        guest = subprocess.Popen([emu, "-g", "1024x768", "-h", disk, ipl],
                                 stdin=subprocess.DEVNULL, stdout=output, stderr=output)
        try:
            window = window_for(guest)
            time.sleep(7 if native else 0.6)
            click(window, 679, 306, 2)  # Edit.Open New.Text
            if native:
                time.sleep(1)
            if compile_source:
                click(window, 30, 26, 1)
                source = NATIVE_SOURCE if native else SOURCE
                for line in source.splitlines():
                    if line:
                        xdo("type", "--delay", 11, line)
                    xdo("key", "Return")
                click(window, 336, 6, 2)  # Edit.Store
                click(window, 60, 124 + (24 if native else 0), 2)  # ORP.Compile New.Text
                time.sleep(8 if native else 1)
            click(window, 63, 136 + (24 if native else 0), 2)  # GuiHello.Greet
            if guest.poll() is not None:
                raise RuntimeError(log.read_text(errors="replace"))
        finally:
            if guest.poll() is None:
                guest.terminate()
            guest.wait(timeout=5)
    assert log.read_bytes() == b"Z", log.read_bytes()


def main():
    if not os.environ.get("DISPLAY"):
        raise SystemExit("test-boot requires an X11 display with xdotool")
    emu, ipl, base, *image = sys.argv[1:]
    native = bool(image)
    with tempfile.TemporaryDirectory() as work:
        directory = Path(work)
        disk = directory / "boot.img"
        # Start with a fresh desktop image even if a user has stored New.Text.
        if native:
            shutil.copyfile(image[0], disk)
            with disk.open("r+b") as image_file:
                volume = Volume(image_file)
                if b"New.Text" in volume.entries:
                    volume.remove(b"New.Text")
                    volume.write_tree()
        else:
            build = Path(ipl).parent
            system_files = [build / "Modules.bin", *sorted((build / "disk-objects").glob("*.sm0"))]
            install(Path(base), disk, system_files)
        desktop(emu, ipl, disk, directory, True, native)
        if not native:
            install(Path(base), disk, system_files)  # Preserve newly saved files during updates.
        with disk.open("r+b") as image_file:
            volume = Volume(image_file)
            assert b"New.Text" in volume.entries and b"GuiHello.m0s" in volume.entries
            assert volume.read_file(b"GuiHello.rm0").startswith(b"POM0")
            # Prove the compiler is lazy. Reboot and execute the saved rm0
            # while the compiler's desktop module is absent from the disk.
            volume.remove(b"ORP.rm0" if native else b"ORP.sm0")
            volume.write_tree()
        desktop(emu, ipl, disk, directory, False, native)

        empty = directory / "no-core.img"
        create_disk(Path(base), empty)
        result = subprocess.run([emu, "-h", empty, ipl], stdin=subprocess.DEVNULL,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=8)
        assert b"Missing Modules.bin" in result.stdout, result.stdout
    print("Cortex-M0 disk boot, on-demand ORP, rm0 restart and missing core PASS")


if __name__ == "__main__":
    main()
