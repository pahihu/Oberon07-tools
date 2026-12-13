.SUFFIXES:
.SUFFIXES: .Mod .Mod.txt .a6m .a7m

O2C=o2c
O2EF=o2ef
O2CFLAGS=-M

ARM_CC ?= arm-none-eabi-gcc
ARM_OBJCOPY ?= arm-none-eabi-objcopy
ARM_READELF ?= arm-none-eabi-readelf
PYTHON ?= python3

# O7ARMv6MP Compile
# O7ARMv6MLinker Link
#
# O7ARMv7MP Compile
# O7ARMv7MTool DecObj DecSym DecBin DecHex
# O7ARMv7MLinker Link

MODS=O7ARMv6MP.Mod \
    O7ARMv7MP.Mod \
    O7ARMv7MTool.Mod \
    O7ARMv6MLinker.Mod \
    O7ARMv7MLinker.Mod
BINS=$(MODS:.Mod=$(EXE))

%$(EXE): %.Mod
	$(O2C) $(DYNEXPORT) $(O2CFLAGS) $(basename $@) | $(O2EF)

%.a7m: %.Mod.txt
	./O7ARMv7MP Compile $<

%.a6m: %.Mod.txt
	./O7ARMv6MP Compile $<

%.bin: %.a7m
	./O7ARMv7MLinker LPC1311 $(basename $<)

all: $(BINS) HelloWord.a7m MicroIEEE754.a6m

O7ARMv6MReal.bin: O7ARMv6MReal.c O7ARMv6MRealEntry.S O7ARMv6MReal.ld pack-armv6m-real.py
	$(ARM_CC) -mcpu=cortex-m0 -mthumb -mfloat-abi=soft -Os -ffreestanding \
		-fno-jump-tables -fno-unwind-tables -fno-asynchronous-unwind-tables \
		-ffunction-sections -fdata-sections -nostdlib -Wl,--gc-sections,--emit-relocs \
		-T O7ARMv6MReal.ld -o $@.elf O7ARMv6MRealEntry.S O7ARMv6MReal.c -lgcc
	$(ARM_OBJCOPY) -O binary -j .text $@.elf $@.text
	$(PYTHON) pack-armv6m-real.py $(ARM_READELF) $@.elf $@.text $@

check: HelloWord.bin
	./O7ARMv7MTool DecBin $<

clean:
	$(RM) sym/* obj/*
	$(RM) *.smb *.a6m *.a7m *.bin *.hex
	$(RM) $(BINS) O7ARMv6MReal.bin.elf O7ARMv6MReal.bin.text
	$(RM) Oberon.Log

# vim:set ts=4 sw=4 noet:

