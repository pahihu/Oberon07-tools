# Project Oberon 2013 on Thumbulator

This target runs the Project Oberon 2013 desktop as native ARMv6-M Thumb
code. It uses ORPC's Cortex-M0 C backend and retains the Oberon viewers,
text editor, fonts, file directory, and drawing tools. The RISC5 sources in
`../PO2013` also provide the shared modules used by this build.

## Build and run

Build ORPC from this checkout first, using the repository's O2C setup and
`ORPC/Makefile.ocg`. The updated compiler preserves addresses of Oberon byte
strings and record descriptor numbers across re-exports. Both matter to the
desktop code. Install the Arm GNU Toolchain with newlib, GNU Make, GNU patch, and Python 3.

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

## Compile and load from the desktop

The ROM includes the repository's `voc-O7` ARMv6-M compiler, adapted to read
source and write object and symbol files through Project Oberon `Files`.
The compiler emits Thumb instructions in the guest. The Cortex-M0 desktop
never needs a host compiler to translate these modules.

Create and store a text named `GuestHello.Mod` with `Edit.Open GuestHello.Mod`
and `Edit.Store`. For a minimal program, use this source.

```oberon
MODULE GuestHello;
  IMPORT SYSTEM;

  PROCEDURE Greet*;
  BEGIN SYSTEM.LOG(79); SYSTEM.LOG(75); SYSTEM.LOG(13)
  END Greet;
END GuestHello.
```

Type these two command lines into an Oberon text and middle-click each
command in order. The second writes `OK` to `System.Log`.

```text
O7ARMv6MP.Compile GuestHello.Mod
GuestHello.Greet
```

- `O7ARMv6MP.Compile ^` compiles the selected filename. `@` compiles source
  beginning at the current selection. Append `/s` to allow changes to a
  module's exported interface.
- A successful compilation writes `GuestHello.rm0` and `GuestHello.m0s`.
  Compile dependencies first so the importing module can read their symbol
  files. Recompile dependents when a dependency's symbol key changes.
- Running `Module.Command` loads and initializes the module and its imports
  on demand. A command is an exported parameterless procedure. Use
  `System.Load Module` to initialize without running a command,
  `System.ShowModules` and `System.ShowCommands Module` to inspect the catalog,
  and `System.Free Module` to unload. Unload dependents before their imports
  and unload a resident module before running a newly compiled copy.
- `SYSTEM.LOG(integer)` writes the low byte to the desktop log. Character 13
  ends a line. The native runtime buffers up to 2,048 output bytes per call.

The `.rm0` object starts with `POM0` and has its own symbol keys. The loader
resolves procedure calls, data references, and type descriptors and checks
object bounds before initializing modules. It preserves the compiler's
ARMv6-M Oberon calling convention and switches conventions on entry from the
desktop.

## Scope

Dynamically loaded modules can import other `.rm0` modules and `SYSTEM`.
The existing desktop modules, including `Texts`, `Display`, and `Oberon`,
are statically linked using ORPC's C ABI. Calling them from `.rm0` modules
would require an ABI bridge. The RISC5 compiler and `.rsc` objects are
available through the RISC5 target. The original `System.Tool` on disk still
contains commands specific to that target.

The on-disk compiler retains the inherited ARMv6-M backend limits, including
type-only `CASE`, 15 imports per module, and a 32-module runtime table.
Imported data references must fit the backend's relocation encodings. Native
assertions return to the desktop and report their source positions.
The ARMv6-M guest objects execute with the same memory privileges as the
desktop.

## Regression test

Run this target under an active display or Xvfb with the patched
Thumbulator. It compiles from a disposable disk, exercises procedure calls
and procedure values, data and type imports, allocation across garbage
collection, REAL arithmetic, import-key rejection, trap recovery, unload
and reload, and object-format rejection.

```sh
make test-native THUMBULATOR=/absolute/path/to/thumbulator
```
