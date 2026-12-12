# Project Oberon 2013 on Thumbulator

This target runs the Project Oberon 2013 desktop as native ARMv6-M Thumb
code. It uses ORPC's Cortex-M0 C backend and retains the Oberon viewers,
text editor, fonts, file directory, and drawing tools. The RISC5 sources in
`../PO2013` also provide the shared modules used by this build.

## Build and run

Build ORPC from this checkout first, using the repository's O2C setup and
`ORPC/Makefile.ocg`. The updated compiler preserves addresses of Oberon byte
strings and record descriptor numbers across re-exports. Both matter to the
desktop code. Install the Arm GNU Toolchain with newlib, GNU Make, and Python 3.

From the root of Oberon07-tools, with a separate checkout of
[pahihu/thumbulator](https://github.com/pahihu/thumbulator) at commit
`da06a03`:

```sh
thumbulator_dir=/absolute/path/to/thumbulator
git -C "$thumbulator_dir" apply "$PWD/Oberon07/PO2013-CortexM0/thumbulator.patch"
make -C "$thumbulator_dir" GUI=1 CC=cc
make -C Oberon07/PO2013-CortexM0 run THUMBULATOR="$thumbulator_dir/thumbulator"
```

On Windows use the executable name produced by Thumbulator's Makefile.
The patch extends the existing framebuffer queries with pointer motion and
three-button state, including brief clicks. The existing text-byte queue and
disk controller handle keyboard and storage. The patch also exposes the host
monotonic millisecond clock for Oberon's task loop.

The launcher boots with a 1024 × 768 window, mounting the writable file
`build/PO2013M0.img` in disk slot 0. The equivalent direct command, from this
directory, is:

```sh
thumbulator -g 1024x768 -h build/PO2013M0.img build/PO2013M0.bin
```

## Desktop and files

Use the middle button to run a command in the initial `CortexM.Tool` viewer,
the left button to place a caret, and the right button to drag a selection.
For a disk and input check, middle-click `Edit.Open New.Text`, place the caret
in the editor and type a line, then middle-click `Edit.Store` in the editor's
menu. Restart Thumbulator with the same image and open `New.Text` again.

The build extracts the Oberon volume from the repository's compressed
RISC5 image. The compact image starts at the original 256 MiB filesystem
offset and is extended to 64 MiB. It keeps the original B-tree and file data
formats. A 1024-byte Oberon sector occupies two Thumbulator transfers.
`BASE_IMAGE` can select another compressed SD image with the same layout
when creating a new disk. Rebuilding the firmware and running `make clean`
preserve the existing disk.

## Scope

Modules and commands are linked into the firmware. Add applications to the
main module's imports and the build's module list as needed. The RISC5
compiler, dynamic `.rsc` loading, and RISC5-specific peripherals remain
in the original target. The original `System.Tool` is still available on
disk and contains some commands specific to that target. Runtime traps print
the module and Oberon source offset to Thumbulator's console.
