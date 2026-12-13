MODULE Kernel; (*Project Oberon sector map and Thumbulator block I/O.*)
  IMPORT SYSTEM;
  CONST SectorSize* = 1024; SectorLength* = SectorSize;
    SectorCount* = 10000H;
    diskOffset = 0E3000000H; diskDrive = 0E3000008H;
    diskMode = 0E3000010H; diskCommand = 0E3000020H;
    diskStatus = 0E3000030H; diskData = 0E3004000H;
    timer = 0E0000050H;
    collectEntry = 40000021H; liveEntry = 40000029H;
    usedEntry = 40000031H; sizeEntry = 40000039H;
  TYPE Measure = PROCEDURE (): INTEGER;
    IsLive = PROCEDURE (address: INTEGER): BOOLEAN;
    Collection = PROCEDURE;
  VAR clock, start: INTEGER; sectorMap: ARRAY SectorCount DIV 32 OF SET;
    NofSectors*: INTEGER;

  PROCEDURE Transfer(offset, address: INTEGER; writing: BOOLEAN);
    VAR i, data, status: INTEGER;
  BEGIN
    SYSTEM.PUT(diskOffset, offset); SYSTEM.PUT(diskDrive, 0); SYSTEM.PUT(diskMode, 0);
    IF writing THEN
      FOR i := 0 TO 508 BY 4 DO
        SYSTEM.GET(address + i, data); SYSTEM.PUT(diskData + i, data)
      END
    END;
    SYSTEM.PUT(diskCommand, ORD(writing)); SYSTEM.GET(diskStatus, status);
    ASSERT(status = 1);
    IF ~writing THEN
      FOR i := 0 TO 508 BY 4 DO
        SYSTEM.GET(diskData + i, data); SYSTEM.PUT(address + i, data)
      END
    END
  END Transfer;

  PROCEDURE Index(sector: INTEGER): INTEGER;
  BEGIN
    ASSERT((sector > 0) & (sector MOD 29 = 0) & (sector DIV 29 < SectorCount));
    RETURN sector DIV 29
  END Index;

  PROCEDURE GetSector*(sector, address: INTEGER);
    VAR offset: INTEGER;
  BEGIN
    offset := Index(sector) * SectorSize;
    Transfer(offset, address, FALSE); Transfer(offset + 512, address + 512, FALSE)
  END GetSector;

  PROCEDURE PutSector*(sector, address: INTEGER);
    VAR offset: INTEGER;
  BEGIN
    offset := Index(sector) * SectorSize;
    Transfer(offset, address, TRUE); Transfer(offset + 512, address + 512, TRUE)
  END PutSector;

  PROCEDURE MarkSector*(sector: INTEGER);
    VAR index, word, bit: INTEGER;
  BEGIN
    index := Index(sector); word := index DIV 32; bit := index MOD 32;
    IF ~(bit IN sectorMap[word]) THEN INCL(sectorMap[word], bit); INC(NofSectors) END
  END MarkSector;

  PROCEDURE FreeSector*(sector: INTEGER);
    VAR index, word, bit: INTEGER;
  BEGIN
    index := Index(sector); word := index DIV 32; bit := index MOD 32;
    IF (index >= 64) & (bit IN sectorMap[word]) THEN
      EXCL(sectorMap[word], bit); DEC(NofSectors)
    END
  END FreeSector;

  PROCEDURE AllocSector*(hint: INTEGER; VAR sector: INTEGER);
    VAR index, first: INTEGER; busy: BOOLEAN;
  BEGIN
    index := hint DIV 29; first := index;
    REPEAT
      index := (index + 1) MOD SectorCount;
      busy := index MOD 32 IN sectorMap[index DIV 32];
      ASSERT(~busy OR (index # first))
    UNTIL ~busy;
    sector := index * 29; MarkSector(sector)
  END AllocSector;

  PROCEDURE Init*;
    VAR i: INTEGER;
  BEGIN
    NofSectors := 0; sectorMap[0] := {0..31}; sectorMap[1] := {0..31};
    FOR i := 2 TO SectorCount DIV 32 - 1 DO sectorMap[i] := {} END
  END Init;

  PROCEDURE Time*(): INTEGER;
    VAR now: INTEGER;
  BEGIN SYSTEM.GET(timer, now); RETURN now - start
  END Time;

  PROCEDURE SetClock*(date: INTEGER);
  BEGIN clock := date
  END SetClock;

  PROCEDURE Clock*(): INTEGER;
  BEGIN RETURN clock
  END Clock;

  PROCEDURE Collect*;
    VAR address: INTEGER; collect: Collection;
  BEGIN address := collectEntry; collect := SYSTEM.VAL(Collection, address); collect
  END Collect;

  PROCEDURE Live*(reference: INTEGER): BOOLEAN;
    VAR address: INTEGER; live: IsLive;
  BEGIN address := liveEntry; live := SYSTEM.VAL(IsLive, address); RETURN live(reference)
  END Live;

  PROCEDURE HeapUsed*(): INTEGER;
    VAR address: INTEGER; measure: Measure;
  BEGIN address := usedEntry; measure := SYSTEM.VAL(Measure, address); RETURN measure()
  END HeapUsed;

  PROCEDURE HeapSize*(): INTEGER;
    VAR address: INTEGER; measure: Measure;
  BEGIN address := sizeEntry; measure := SYSTEM.VAL(Measure, address); RETURN measure()
  END HeapSize;

BEGIN SYSTEM.GET(timer, start)
END Kernel.
