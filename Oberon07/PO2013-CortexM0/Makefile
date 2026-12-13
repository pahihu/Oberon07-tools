.DEFAULT_GOAL := all

ORPC ?= $(abspath ../../ORPC/ORPC)
OCG_RUNTIME_DIR ?= $(abspath ../../ORPC)
CROSS_COMPILE ?= arm-none-eabi-
THUMBULATOR ?= thumbulator
PYTHON ?= python3
PATCH ?= patch
CFLAGS ?= -Os -g -std=gnu11 -ffunction-sections -fdata-sections -fno-strict-aliasing
BASE_IMAGE ?= ../riscw/RISC-8.3.2020.img.gz

SHARED = Fonts Texts Viewers MenuViewers Edit Graphics GraphicFrames Draw \
         GraphTool Rectangles Curves Checkers Hilbert Sierpinski Stars Hello
COMPILER = O7S O7B O7ARMv6M O7ARMv6MG O7ARMv6MP
COMPILER_SOURCES = $(addprefix ../../voc-O7/,$(addsuffix .Mod,$(COMPILER)))
SOURCES = $(wildcard *.Mod) $(addprefix ../PO2013/,$(addsuffix .Mod.txt,$(SHARED)))
RUNTIME = $(abspath board.h)
LDSCRIPT = $(abspath thumbulator.ld)

.PHONY: all firmware image run test-native clean
all: firmware image
firmware: build/PO2013M0.bin
image: build/PO2013M0.img

build build/native-test:
	mkdir -p $@

# Separate translation directories keep the two ORPC command catalogs and
# generated symbols independent, including during parallel builds.
build/PO2013M0.mk: | build
build/native-test/NativeSmoke.mk: tests/NativeSmoke.Mod | build/native-test

build/PO2013M0.mk build/native-test/NativeSmoke.mk: $(SOURCES) $(COMPILER_SOURCES) \
        native-compiler.patch Makefile $(wildcard $(ORPC))
	cp $(filter %.Mod,$(SOURCES)) "$(@D)/"
	@for path in $(COMPILER_SOURCES); do \
	    expand -t 4 "$$path" | sed 's/[[:blank:]]*$$//' > "$(@D)/$${path##*/}" || exit; \
	done
	@for m in $(SHARED); do cp "../PO2013/$$m.Mod.txt" "$(@D)/$$m.Mod" || exit; done
	@if test "$(notdir $@)" = NativeSmoke.mk; then cp tests/NativeSmoke.Mod "$(@D)/"; fi
	$(PATCH) --silent --batch -d "$(@D)" -p1 < native-compiler.patch
	cd "$(@D)" && "$(ORPC)" Compile "$(@F:.mk=.Mod)/bm0K"
	touch "$@"

build/PO2013M0: build/PO2013M0.mk
build/native-test/NativeSmoke: build/native-test/NativeSmoke.mk

build/PO2013M0 build/native-test/NativeSmoke: board.c heap.c native_loader.c board.h startup.S $(LDSCRIPT) \
              $(OCG_RUNTIME_DIR)/ocg_runtime.h $(OCG_RUNTIME_DIR)/ocg_cortex.h
	$(MAKE) -C "$(@D)" -f "$(@F).mk" \
	    OCG_RUNTIME_DIR="$(OCG_RUNTIME_DIR)" CROSS_COMPILE="$(CROSS_COMPILE)" \
	    LDSCRIPT="$(LDSCRIPT)" STARTUP_OBJS=startup.o EXTRA_OBJS="board.o heap.o native_loader.o" \
	    VPATH="$(CURDIR)" CPPFLAGS="-I. -include $(RUNTIME) $(CPPFLAGS)" \
	    CFLAGS="$(CFLAGS)"

%.bin: %
	$(CROSS_COMPILE)objcopy -O binary $< $@

# This image is writable user data. Ordinary builds and clean preserve it.
build/PO2013M0.img: | build
	$(PYTHON) mkdisk.py "$(BASE_IMAGE)" "$@"

run: all
	"$(THUMBULATOR)" -g 1024x768 -h build/PO2013M0.img build/PO2013M0.bin

test-native: build/native-test/NativeSmoke.bin
	$(PYTHON) -B tests/native-smoke.py "$(THUMBULATOR)" "$(BASE_IMAGE)" "$<"

clean:
	@test ! -d build || find build -maxdepth 1 -type f ! -name '*.img' -delete
	$(RM) -r build/native-test
