"""Run the on-disk compiler regression with a fresh Project Oberon volume."""

import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from mkdisk import create_disk


def main():
    thumbulator, base_image, firmware = sys.argv[1:]
    with tempfile.TemporaryDirectory() as directory:
        disk = Path(directory) / "native-test.img"
        create_disk(Path(base_image), disk)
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


if __name__ == "__main__":
    main()
