# The native core uses host-compiled Oberon objects and a small machine runtime.
CC = $(CROSS_COMPILE)gcc
TARGET_FLAGS = -mcpu=cortex-m0 -mthumb -mfloat-abi=soft
CORE = core_start.o board.o heap.o native_boot.o native_loader.o po_linked.o
VPATH = $(PORT)

.PHONY: all
all: IPL.bin Modules.bin

%.o: %.c
	$(CC) $(TARGET_FLAGS) $(CPPFLAGS) $(CFLAGS) -DPO_NATIVE_BOOT -MMD -MP -c $< -o $@

core_start.o: $(PORT)/startup.S
	$(CC) $(TARGET_FLAGS) $(CPPFLAGS) -DPO_DISK_BOOT -DPO_NATIVE_BOOT -c $< -o $@

po_linked.o: po_linked.S
	$(CC) $(TARGET_FLAGS) -c $< -o $@

Modules.elf: $(CORE) $(PORT)/modules.ld
	$(CC) $(TARGET_FLAGS) $(LDFLAGS) -nostartfiles -T$(PORT)/modules.ld -o $@ $(CORE) -lm

IPL.elf: ipl.o ipl_entry.o $(PORT)/ipl.ld
	$(CC) $(TARGET_FLAGS) -nostdlib -Wl,--gc-sections -T$(PORT)/ipl.ld -o $@ $(filter %.o,$^) -lgcc

ipl_entry.o: $(PORT)/ipl.S
	$(CC) $(TARGET_FLAGS) $(CPPFLAGS) -c $< -o $@

%.bin: %.elf
	$(CROSS_COMPILE)objcopy -O binary $< $@

-include $(CORE:.o=.d) ipl.d
