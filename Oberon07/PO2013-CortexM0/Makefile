.DEFAULT_GOAL := all

ORPC ?= $(abspath ../../ORPC/ORPC)
OCG_RUNTIME_DIR ?= $(abspath ../../ORPC)
CROSS_COMPILE ?= arm-none-eabi-
THUMBULATOR ?= thumbulator
PYTHON ?= python3
CFLAGS ?= -Os -g -std=gnu11 -ffunction-sections -fdata-sections -fno-strict-aliasing
BASE_IMAGE ?= ../riscw/RISC-8.3.2020.img.gz

SHARED = Fonts Texts Viewers MenuViewers Edit Graphics GraphicFrames Draw \
         GraphTool Rectangles Curves Checkers Hilbert Sierpinski Stars Hello
SOURCES = $(wildcard *.Mod) $(addprefix ../PO2013/,$(addsuffix .Mod.txt,$(SHARED)))
RUNTIME = $(abspath board.h)
LDSCRIPT = $(abspath thumbulator.ld)
RUNTIME_HEADERS = $(OCG_RUNTIME_DIR)/ocg_runtime.h $(OCG_RUNTIME_DIR)/ocg_cortex.h

.PHONY: all firmware image run test-native test-boot clean
all: firmware image
firmware: build/disk.stamp
image: build/PO2013M0.img

build build/native-test:
	mkdir -p $@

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

SUPPORT = board.c heap.c native_loader.c desktop_log.c board.h startup.S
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

run: all
	"$(THUMBULATOR)" -g 1024x768 -h build/PO2013M0.img build/IPL.bin

test-native: build/native-test/NativeSmoke.bin
	$(PYTHON) -B tests/native-smoke.py "$(THUMBULATOR)" "$(BASE_IMAGE)" "$<"

test-boot: all
	$(PYTHON) -B tests/disk-boot.py "$(THUMBULATOR)" build/IPL.bin "$(BASE_IMAGE)"

clean:
	@test ! -d build || find build -maxdepth 1 -type f ! -name '*.img' -delete
	$(RM) -r build/native-test build/disk-objects
