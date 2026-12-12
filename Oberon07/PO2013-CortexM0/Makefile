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

.PHONY: all firmware image run clean
all: firmware image
firmware: build/PO2013M0.bin
image: build/PO2013M0.img

build:
	mkdir -p $@

build/PO2013M0.mk: $(SOURCES) Makefile $(wildcard $(ORPC)) | build
	cp $(filter %.Mod,$(SOURCES)) build/
	@for m in $(SHARED); do cp ../PO2013/$$m.Mod.txt build/$$m.Mod || exit; done
	cd build && "$(ORPC)" Compile PO2013M0.Mod/bm0K
	touch "$@"

build/PO2013M0: build/PO2013M0.mk board.c heap.c board.h startup.S $(LDSCRIPT) \
              $(OCG_RUNTIME_DIR)/ocg_runtime.h $(OCG_RUNTIME_DIR)/ocg_cortex.h
	$(MAKE) -C build -f PO2013M0.mk \
	    OCG_RUNTIME_DIR="$(OCG_RUNTIME_DIR)" CROSS_COMPILE="$(CROSS_COMPILE)" \
	    LDSCRIPT="$(LDSCRIPT)" STARTUP_OBJS=startup.o EXTRA_OBJS="board.o heap.o" \
	    VPATH=.. CPPFLAGS="-I. -include $(RUNTIME)" \
	    CFLAGS="$(CFLAGS)"

build/PO2013M0.bin: build/PO2013M0
	$(CROSS_COMPILE)objcopy -O binary $< $@

# This image is writable user data. Ordinary builds and clean preserve it.
build/PO2013M0.img: | build
	$(PYTHON) mkdisk.py "$(BASE_IMAGE)" "$@"

run: all
	"$(THUMBULATOR)" -g 1024x768 -h build/PO2013M0.img build/PO2013M0.bin

clean:
	@test ! -d build || find build -maxdepth 1 -type f ! -name '*.img' -delete
