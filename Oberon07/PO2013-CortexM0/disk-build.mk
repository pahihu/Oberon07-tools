# Included after the generated ORPC makefile inside build/.
CORE = Kernel.o FileDir.o Files.o ModuleInfo.o Modules.o Native.o
RUNTIME = board.o heap.o native_loader.o system_loader.o
OBJECTS_FOR_DISK = $(filter-out PO2013M0.o,$(OBJECTS))
TARGET_CC = $(CC) $(OCG_TARGET_FLAGS)
TARGET_FLAGS = $(CPPFLAGS) $(CFLAGS)

.PHONY: disk
disk: IPL.bin Modules.bin

# AAPCS log glue has the same lifetime as the Oberon object.
OberonDisk.o: Oberon.o desktop_log.o
	$(CROSS_COMPILE)ld -r -o $@ $^

disk-objects.stamp: $(OBJECTS_FOR_DISK) OberonDisk.o $(PORT)/disk_objects.py
	$(PYTHON) -B $(PORT)/disk_objects.py . disk-objects
	touch $@

# The packer determines which runtime and core addresses desktop objects need.
core_exports.c: disk-objects.stamp
	@test -s $@

core_start.o: $(PORT)/startup.S
	$(TARGET_CC) $(TARGET_FLAGS) -DPO_DISK_BOOT -c $< -o $@

Modules.elf: core_start.o $(CORE) $(RUNTIME) core_exports.o $(PORT)/modules.ld
	$(TARGET_CC) $(LDFLAGS) -nostartfiles -T$(PORT)/modules.ld -o $@ $(filter %.o,$^) $(LDLIBS)

Modules.bin: Modules.elf
	$(CROSS_COMPILE)objcopy -O binary $< $@

IPL.elf: ipl.o ipl_entry.o $(PORT)/ipl.ld
	$(TARGET_CC) -nostdlib -Wl,--gc-sections -T$(PORT)/ipl.ld -o $@ $(filter %.o,$^) -lgcc

ipl_entry.o: $(PORT)/ipl.S
	$(TARGET_CC) $(TARGET_FLAGS) -c $< -o $@

IPL.bin: IPL.elf
	$(CROSS_COMPILE)objcopy -O binary $< $@

system_loader.o desktop_log.o: Modules.h Files.h Oberon.h
-include $(RUNTIME:.o=.d) desktop_log.d ipl.d
