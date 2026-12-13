# Project Oberon 2013 on Thumbulator

This target runs the Project Oberon 2013 desktop on Thumbulator as ARMv6-M
Thumb code. It boots from a compact Project Oberon disk image.

1. `IPL.bin` is the Thumbulator ROM. It looks up `Modules.bin` in the disk
   directory, copies it to SRAM, and transfers control.
2. `Modules.bin` is the prelinked inner core. It contains `Kernel`, `Modules`,
   `FileDir`, `Files`, and the runtime and ABI support they need.
3. The core relocates and initializes `System.rm0` and its dependencies from
   disk, then starts `Oberon.Loop`. Applications and the compiler are loaded
   when a command or import first references them.

## Build and run

Build ORPC from this checkout first, using the repository's O2C setup and
`ORPC/Makefile.ocg`. The updated compiler preserves addresses of Oberon byte
strings and record descriptor numbers across re-exports. Install the Arm GNU
Toolchain with newlib, GNU Make, and Python 3.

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
`build/NativeM0.img` in disk slot 0. The boot image contains both
`Modules.bin` and the desktop objects. The equivalent direct command, from
this directory, is:

```sh
thumbulator -g 1024x768 -h build/NativeM0.img build/native-image/IPL.bin
```

On first build, the installer extracts the Oberon volume from the repository's
compressed RISC5 image, starting at its 256 MiB filesystem offset, and extends
the compact image to 64 MiB. A 1024-byte Oberon sector occupies two Thumbulator
transfers. `BASE_IMAGE` can select another compressed SD image with the same
layout. Subsequent builds update the packaged system files in the compact
image while preserving other files. `make clean` preserves the image.

## Host bootstrap compiler

`make bootstrap-native` builds the host compiler and produces
`Thumb.rm0`, `Input.rm0` and their `.m0s` symbol files in `build/bootstrap`.
The bootstrap needs ORPC and a compiler with a 32-bit host C ABI. On x86-64
Linux, the default is GCC with `-m32` and the 32-bit C development libraries.
Set `CROSS_HOST_CC` and `CROSS_HOST_FLAGS` for another 32-bit host toolchain.
Set `CROSS_HOST_RUN=qemu-i386` if the host needs an emulator to execute i386
binaries.

ORPC builds the host executable from the same `ORS`, `ORB`, `ORP`, `ORG` and
`Thumb` sources used by the on-disk compiler. Only the host file, font and
desktop adapters are specific to the cross-compiler. Its generated code uses
the native Oberon calling convention and record layout.

To compile other modules, run the compiler in the output directory and pass
one source path per line on standard input, in dependency order. The compiler
reads imports from the `.m0s` files in that directory and stops at the first
compilation error.

```sh
make cross-compiler
mkdir -p build/objects
cd build/objects
printf '%s\n' ../../Thumb.Mod ../../Input.Mod | ../cross/CrossCompile
```

## Native boot image

`make native-image` creates `build/NativeM0.img` and
`build/native-image/IPL.bin`. It builds the native versions of `Kernel`,
`FileDir`, `Files` and `Modules` with the host cross-compiler. `orl_m0.py`
follows ORL's dependency-first linking model. It checks each import's symbol
key, resolves native relocations, and emits the resident module table.
GNU ld places the result alongside the machine startup, allocator and
loader to form `Modules.bin`.

The IPL reads `Modules.bin` from disk. Its prelinked `Modules` starts the
loader through the native `Files`, `FileDir` and `Kernel`, then loads
`System.rm0` and its desktop imports. The image includes writable storage,
the standard desktop and drawing modules, and the on-disk compiler.
It ships their sources and `.m0s` symbol files for recompilation.
The build stages ASCII module sources with CRLF line endings for `Edit.Open`.

The default `make` and `make run` targets build and launch this image.
`make run-legacy` launches the separate ORPC-based desktop.

## Desktop and compiler

Use the middle button to run a command in the initial `CortexM.Tool` viewer,
the left button to place a caret, and the right button to drag a selection.

The compiler runs from `ORP.rm0` and reads and writes through Project Oberon
`Files`. This target uses the Project Oberon `ORS`, `ORB`, and `ORP` front end
with its Cortex-M0 `ORG` and Thumb emitter in this directory.
Compiling source inside the desktop requires only these disk modules.
The firmware and distribution build uses ORPC and the Arm GNU toolchain.
There is no `voc-O7` build dependency or compiler patch to apply.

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
ORP.Compile GuestHello.Mod
GuestHello.Greet
```

- `ORP.Compile ^` compiles the selected filename. `@` compiles source
  beginning at the current selection. Append `/s` to allow changes to a
  module's exported interface.
- A successful compilation writes `GuestHello.rm0` and `GuestHello.m0s`.
  Compile dependencies first so the importing module can read their symbol
  files. Recompile dependents when a dependency's symbol key changes.
- Running `Module.Command` loads and initializes the module and its imports
  on demand. A command is an exported parameterless procedure. Use
  `System.Load Module` to initialize without running a command and
  `System.ShowModules` and `System.ShowCommands Module` to inspect the catalog.
- Use `System.Free Module` to unload a guest `.rm0` module. Unload dependents
  before their imports and unload a resident module before running a newly
  compiled copy.
- `SYSTEM.LOG(integer)` writes the low byte to the desktop log. Character 13
  ends a line. The native runtime buffers up to 2,048 output bytes per call.

## Object formats and scope

The native desktop and on-disk compiler share the `.rm0` calling convention
and record layout. Objects use the `POM0` signature and individual symbol
keys. `ORP.Compile Thumb.Mod ORS.Mod ORB.Mod ORG.Mod ORP.Mod` rebuilds the
compiler from its on-disk sources. The new compiler is used after a reboot
or after unloading the resident compiler modules in reverse import order.

The four startup modules are linked into `Modules.bin` during the host
build. Its symbol files are installed so that the on-disk compiler can
compile modules that import the prelinked core.

The loader supports 55 resident native modules. Each module can import up to
15 other modules, plus `SYSTEM`. `CASE` supports type dispatch.

The compiler emits version 2 of `.rm0`. It relocates static data, procedure
addresses and type descriptors using full-width addresses or export indices.
Direct calls use the architectural Thumb `BL` range. The loader still accepts
version 1 objects with their original relocation encodings. Version 1
references that use the module table can only address its first 32 slots.
Recompile those objects to make them independent of the slot assignment.

Native assertions return to the desktop and report their source positions.
The ARMv6-M guest objects execute with the same memory privileges as the
desktop.

## Regression tests

Run these targets with the patched Thumbulator on X11 or Xvfb.

- `test-boot` uses `xdotool` on a dedicated display to drive the editor, compile
  on disk, and run the saved object after a restart with `ORP.rm0` removed.
  It also checks that the IPL reports a missing `Modules.bin`.
- `test-native` exercises procedure calls and procedure values, data and type
  imports, allocation across garbage collection, REAL arithmetic, import-key
  rejection, trap recovery, unload and reload, and object-format rejection.
  It also fills all 55 native module slots, exercises imported data at offsets
  above 64 KiB, and checks calls over 4,096 halfwords apart and export indices
  above 255.
- `test-cross` loads host-built `.rm0` objects on Thumbulator, including the
  real `Thumb` and `Input` modules. It then rebuilds them on disk and compares
  every object and symbol file byte for byte.
- `test-native-image` checks the prelinked core, reads and writes through
  indirect disk sectors, exercises nested trap recovery, and rebuilds all
  five compiler modules on disk. It compares every rebuilt object and symbol
  file byte for byte with the host build and reboots into the rebuilt compiler.
- `test-legacy-boot` runs the disk boot regression against the legacy image.

```sh
make test-native-image test-cross THUMBULATOR=/absolute/path/to/thumbulator
```
