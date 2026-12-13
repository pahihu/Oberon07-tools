# Project Oberon 2013 on Thumbulator

This target runs the Project Oberon 2013 desktop on Thumbulator as ARMv6-M
Thumb code. It boots from a compact Project Oberon disk image.

1. `IPL.bin` is the Thumbulator ROM. It looks up `Modules.bin` in the disk
   directory, copies it to SRAM, and transfers control.
2. `Modules.bin` is the prelinked inner core. It contains `Kernel`, `Modules`,
   `FileDir`, `Files`, and the runtime and ABI support they need.
3. The core relocates and initializes `System.sm0` and its dependencies from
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
`build/PO2013M0.img` in disk slot 0. The boot image contains both
`Modules.bin` and the desktop objects. The equivalent direct command, from
this directory, is:

```sh
thumbulator -g 1024x768 -h build/PO2013M0.img build/IPL.bin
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
loader through the native `Files`, `FileDir` and `Kernel` modules and runs
`NativeBoot.Run` from `NativeBoot.rm0`. That command loads `Input.rm0`, checks
the pointer interface and writes `OK` to the emulator's serial output.
The image contains `.rm0` dynamic objects and the prelinked `Modules.bin`.
The installer removes RISC5 and legacy Cortex-M0 objects from this image.

```sh
make run-native-image THUMBULATOR=/absolute/path/to/thumbulator
```

This image exercises the native boot chain. Its filesystem supports the
reads needed by the loader. The full desktop and on-disk compiler still use
the existing desktop image while their native modules and filesystem writes
are being ported.

## Desktop and compiler

Use the middle button to run a command in the initial `CortexM.Tool` viewer,
the left button to place a caret, and the right button to drag a selection.

The compiler runs from `ORP.sm0` and reads and writes through Project Oberon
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

The desktop modules, including `Texts`, `Display`, and `Oberon`, use
ORPC's AAPCS-based C ABI. They are packaged as relocatable `.sm0` files
and stay resident once loaded. The distribution build assigns symbol slots
and a build key, so these objects and `Modules.bin` must come from the same
build. The loader resolves ARM absolute data and Thumb call relocations.

The on-disk compiler emits `.rm0` objects with the `POM0` signature and
individual symbol keys. They can import other `.rm0` modules and `SYSTEM`.
Calling desktop `.sm0` procedures from a guest `.rm0` module would require
an ABI bridge. The RISC5 compiler and `.rsc` objects are available through the
RISC5 target. The original `System.Tool` on disk still contains commands
specific to that target.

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
  on disk, and run the saved object after a restart with `ORP.sm0` removed.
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
- `test-native-image` checks the four prelinked modules, loads a native object
  that spans indirect disk sectors, exercises trap recovery in nested module
  calls, and checks startup with `Input.rm0` or `Modules.bin` missing.

```sh
make test-native test-boot THUMBULATOR=/absolute/path/to/thumbulator
```
