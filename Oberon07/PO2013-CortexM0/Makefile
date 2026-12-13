.DEFAULT_GOAL := all

ORPC ?= $(abspath ../../ORPC/ORPC)
OCG_RUNTIME_DIR ?= $(abspath ../../ORPC)
CROSS_COMPILE ?= arm-none-eabi-
THUMBULATOR ?= thumbulator
PYTHON ?= python3
CROSS_HOST_CC ?= gcc
CROSS_HOST_FLAGS ?= -m32
CROSS_HOST_RUN ?=
CROSS_HOST_CPPFLAGS ?=
CROSS_HOST_LDFLAGS ?=
CFLAGS ?= -Os -g -std=gnu11 -ffunction-sections -fdata-sections -fno-strict-aliasing
BASE_IMAGE ?= ../riscw/RISC-8.3.2020.img.gz

SHARED = Fonts Texts Viewers MenuViewers Edit Graphics GraphicFrames Draw \
         GraphTool Rectangles Curves Checkers Hilbert Sierpinski Stars Hello
SOURCES = $(wildcard *.Mod) $(addprefix ../PO2013/,$(addsuffix .Mod.txt,$(SHARED)))
RUNTIME = $(abspath board.h)
SUPPORT = board.c heap.c native_loader.c desktop_log.c board.h startup.S
LDSCRIPT = $(abspath thumbulator.ld)
RUNTIME_HEADERS = $(OCG_RUNTIME_DIR)/ocg_runtime.h $(OCG_RUNTIME_DIR)/ocg_cortex.h

.PHONY: all firmware image run cross-compiler bootstrap-native native-image run-native-image \
        legacy-image run-legacy test-native-image test-native test-boot test-legacy-boot test-cross clean
all: native-image
firmware: build/native-image/core.stamp
image: native-image
legacy-image: build/PO2013M0.img

build build/native-test:
	mkdir -p $@

CROSS_SOURCES = $(wildcard cross/*.Mod) ORS.Mod ORB.Mod ORP.Mod ORG.Mod Thumb.Mod

build/cross/CrossCompile.mk: $(CROSS_SOURCES) ../PO2013/Texts.Mod.txt Makefile $(wildcard $(ORPC))
	mkdir -p "$(@D)"
	cp $(CROSS_SOURCES) "$(@D)/"
	cp ../PO2013/Texts.Mod.txt "$(@D)/Texts.Mod"
	cd "$(@D)" && "$(ORPC)" Compile CrossCompile.Mod/bav5
	touch "$@"

cross-compiler: build/cross/CrossCompile

build/cross/CrossCompile: build/cross/CrossCompile.mk cross/host_files.c $(RUNTIME_HEADERS)
	$(MAKE) -C "$(@D)" -f CrossCompile.mk OCG_RUNTIME_DIR="$(OCG_RUNTIME_DIR)" \
	    CC="$(CROSS_HOST_CC)" OCG_TARGET_FLAGS="$(CROSS_HOST_FLAGS)" \
	    CPPFLAGS="-I. $(CROSS_HOST_CPPFLAGS)" LDFLAGS="$(CROSS_HOST_LDFLAGS)" \
	    EXTRA_OBJS=host_files.o VPATH="$(CURDIR)/cross"

BOOTSTRAP_MODULES = Thumb.Mod Input.Mod
bootstrap-native: build/bootstrap/native.stamp

build/bootstrap/native.stamp: build/cross/CrossCompile $(BOOTSTRAP_MODULES) Makefile
	mkdir -p "$(@D)"
	cd "$(@D)" && printf '%s\n' $(foreach source,$(BOOTSTRAP_MODULES),"$(CURDIR)/$(source)") | \
	    $(CROSS_HOST_RUN) "$(abspath build/cross/CrossCompile)"
	touch "$@"

NATIVE_CORE = native/Kernel.Mod native/FileDir.Mod native/Files.Mod native/Modules.Mod
PO = ../PO2013
NATIVE_DESKTOP = Input.Mod native/Display.Mod $(PO)/Fonts.Mod.txt $(PO)/Texts.Mod.txt \
    $(PO)/Viewers.Mod.txt native/Oberon.Mod $(PO)/MenuViewers.Mod.txt TextFrames.Mod \
    native/System.Mod $(PO)/Edit.Mod.txt Thumb.Mod ORS.Mod ORB.Mod ORG.Mod ORP.Mod \
    $(addprefix $(PO)/,$(addsuffix .Mod.txt,Graphics GraphicFrames Draw GraphTool \
        Rectangles Curves Checkers Hilbert Sierpinski Stars Hello))
NATIVE_IMAGE_SOURCES = $(NATIVE_CORE) $(NATIVE_DESKTOP)
NATIVE_SOURCES = $(patsubst %.txt,%,$(notdir $(NATIVE_IMAGE_SOURCES)))
NATIVE_OBJECTS = $(patsubst %.Mod,%.rm0,$(patsubst %.txt,%,$(notdir $(NATIVE_DESKTOP))))
NATIVE_FILES = $(addprefix build/native-image/,$(NATIVE_OBJECTS) $(NATIVE_SOURCES) \
                 $(NATIVE_SOURCES:.Mod=.m0s))

build/native-image/native.stamp: build/cross/CrossCompile $(NATIVE_IMAGE_SOURCES) Makefile
	mkdir -p "$(@D)"
	@for source in $(NATIVE_IMAGE_SOURCES); do base=$${source##*/}; \
	    cp "$$source" "$(@D)/$${base%.txt}" || exit; done
	cd "$(@D)" && printf '%s\n' $(NATIVE_SOURCES) | \
	    $(CROSS_HOST_RUN) "$(abspath build/cross/CrossCompile)"
	touch "$@"

build/native-image/po_linked.S: build/native-image/native.stamp orl_m0.py
	$(PYTHON) -B orl_m0.py "$(@D)" "$@" Modules

build/native-image/core.stamp: build/native-image/po_linked.S $(SUPPORT) \
        native_boot.c native_image.h ipl.c ipl.S disk_port.h ipl.ld modules.ld native-build.mk
	$(MAKE) -C "$(@D)" -f "$(CURDIR)/native-build.mk" \
	    PORT="$(CURDIR)" CROSS_COMPILE="$(CROSS_COMPILE)" CPPFLAGS="$(CPPFLAGS)" CFLAGS="$(CFLAGS)"
	touch "$@"

native-image: build/NativeM0.img

build/NativeM0.img: build/native-image/core.stamp install_disk.py mkdisk.py
	$(PYTHON) -B install_disk.py --native-only "$(BASE_IMAGE)" "$@" \
	    build/native-image/Modules.bin $(NATIVE_FILES)

run-native-image: native-image
	"$(THUMBULATOR)" -g 1024x768 -h build/NativeM0.img build/native-image/IPL.bin

test-native-image: native-image
	$(PYTHON) -B tests/native-image.py "$(THUMBULATOR)" build/native-image/IPL.bin "$(BASE_IMAGE)" \
	    $(CROSS_HOST_RUN) "$(abspath build/cross/CrossCompile)"

# Separate translation directories keep the two ORPC command catalogs and
# generated symbols independent, including during parallel builds.
build/PO2013M0.mk: | build
build/native-test/NativeSmoke.mk: tests/NativeSmoke.Mod | build/native-test

build/PO2013M0.mk build/native-test/NativeSmoke.mk: $(SOURCES) \
        Makefile $(wildcard $(ORPC))
	cp $(filter %.Mod,$(SOURCES)) "$(@D)/"
	@for m in $(SHARED); do cp "../PO2013/$$m.Mod.txt" "$(@D)/$$m.Mod" || exit; done
	@if test "$(notdir $@)" = NativeSmoke.mk; then cp tests/NativeSmoke.Mod "$(@D)/"; fi
	cd "$(@D)" && "$(ORPC)" Compile "$(@F:.mk=.Mod)/bm0K"
	touch "$@"

# The normal firmware is the ROM IPL plus the core and per-module disk files.
build/disk.stamp: build/PO2013M0.mk $(SUPPORT) system_loader.c system_loader.h                   ipl.c ipl.S disk_port.h ipl.ld modules.ld disk-build.mk disk_objects.py $(RUNTIME_HEADERS)
	$(MAKE) -C build -f PO2013M0.mk -f "$(CURDIR)/disk-build.mk" disk 	    PORT="$(CURDIR)" PYTHON="$(PYTHON)" 	    OCG_RUNTIME_DIR="$(OCG_RUNTIME_DIR)" CROSS_COMPILE="$(CROSS_COMPILE)" 	    VPATH="$(CURDIR)" CPPFLAGS="-I. -I$(CURDIR) -include $(RUNTIME) $(CPPFLAGS)" 	    CFLAGS="$(CFLAGS)"
	touch "$@"

build/native-test/NativeSmoke: build/native-test/NativeSmoke.mk $(SUPPORT) static_test.c $(LDSCRIPT) $(RUNTIME_HEADERS)
	$(MAKE) -C "$(@D)" -f "$(@F).mk" 	    OCG_RUNTIME_DIR="$(OCG_RUNTIME_DIR)" CROSS_COMPILE="$(CROSS_COMPILE)" 	    LDSCRIPT="$(LDSCRIPT)" STARTUP_OBJS=startup.o 	    EXTRA_OBJS="board.o heap.o native_loader.o desktop_log.o static_test.o" 	    VPATH="$(CURDIR)" CPPFLAGS="-I. -include $(RUNTIME) $(CPPFLAGS)" CFLAGS="$(CFLAGS)"

%.bin: %
	$(CROSS_COMPILE)objcopy -O binary $< $@

# Update only system files in the writable image, preserving user files.
build/PO2013M0.img: build/disk.stamp install_disk.py mkdisk.py
	$(PYTHON) -B install_disk.py "$(BASE_IMAGE)" "$@" build/Modules.bin build/disk-objects/*.sm0

run: run-native-image

run-legacy: legacy-image
	"$(THUMBULATOR)" -g 1024x768 -h build/PO2013M0.img build/IPL.bin

test-native: build/native-test/NativeSmoke.bin
	$(PYTHON) -B tests/native-smoke.py "$(THUMBULATOR)" "$(BASE_IMAGE)" "$<"

test-cross: build/native-test/NativeSmoke.bin build/cross/CrossCompile
	$(PYTHON) -B tests/native-smoke.py "$(THUMBULATOR)" "$(BASE_IMAGE)" "$<" \
	    $(CROSS_HOST_RUN) "$(abspath build/cross/CrossCompile)"

test-boot: native-image
	$(PYTHON) -B tests/disk-boot.py "$(THUMBULATOR)" build/native-image/IPL.bin "$(BASE_IMAGE)" build/NativeM0.img

test-legacy-boot: legacy-image
	$(PYTHON) -B tests/disk-boot.py "$(THUMBULATOR)" build/IPL.bin "$(BASE_IMAGE)"

clean:
	@test ! -d build || find build -maxdepth 1 -type f ! -name '*.img' -delete
	$(RM) -r build/native-test build/disk-objects build/cross build/bootstrap build/native-image
