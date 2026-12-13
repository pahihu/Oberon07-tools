MODULE Kernel; (*Thumbulator block I/O for the native boot core.*)
  IMPORT SYSTEM;
  CONST SectorSize* = 1024;
    count = 10000H;
    diskOffset = 0E3000000H; diskDrive = 0E3000008H;
    diskMode = 0E3000010H; diskCommand = 0E3000020H;
    diskStatus = 0E3000030H; diskData = 0E3004000H;

  PROCEDURE GetBlock(offset, address: INTEGER): BOOLEAN;
    VAR i, data, status: INTEGER;
  BEGIN
    SYSTEM.PUT(diskOffset, offset); SYSTEM.PUT(diskDrive, 0);
    SYSTEM.PUT(diskMode, 0); SYSTEM.PUT(diskCommand, 0);
    SYSTEM.GET(diskStatus, status);
    IF status = 1 THEN
      FOR i := 0 TO 508 BY 4 DO
        SYSTEM.GET(diskData + i, data); SYSTEM.PUT(address + i, data)
      END
    END;
    RETURN status = 1
  END GetBlock;

  PROCEDURE GetSector*(sector, address: INTEGER): BOOLEAN;
    VAR offset: INTEGER; valid: BOOLEAN;
  BEGIN
    valid := (sector > 0) & (sector MOD 29 = 0) & (sector DIV 29 < count);
    IF valid THEN
      offset := sector DIV 29 * SectorSize;
      valid := GetBlock(offset, address) & GetBlock(offset + 512, address + 512)
    END;
    RETURN valid
  END GetSector;
END Kernel.
