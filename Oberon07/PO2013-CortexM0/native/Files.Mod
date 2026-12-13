MODULE Files; (*Read-only Project Oberon volume access for the native loader.*)
  IMPORT SYSTEM, Kernel, FileDir;
  CONST FileMark = 9BA71D86H; HeaderSize = 352;
    SectorSize = Kernel.SectorSize; Direct = 64; IndexEntries = 256;
    MaxSectors = Direct + 12 * IndexEntries;
    installEntry = 40000019H;
  TYPE Page = ARRAY SectorSize DIV 4 OF INTEGER;
    OpenFile = PROCEDURE (name: ARRAY OF CHAR): INTEGER;
    GetLength = PROCEDURE (file: INTEGER): INTEGER;
    ReadFile = PROCEDURE (file, address, length: INTEGER): BOOLEAN;
    InstallIO = PROCEDURE (open: OpenFile; length: GetLength; read: ReadFile);
  VAR head, extension, page: Page;

  PROCEDURE Header(file: INTEGER; VAR page: Page): BOOLEAN;
  BEGIN
    RETURN Kernel.GetSector(file, SYSTEM.ADR(page)) & (page[0] = FileMark) &
      (page[9] >= 0) & (page[9] < MaxSectors) & (page[10] > 0) &
      (page[10] <= SectorSize) & (page[9] * SectorSize + page[10] >= HeaderSize)
  END Header;

  PROCEDURE Open*(name: ARRAY OF CHAR): INTEGER;
  BEGIN RETURN FileDir.Find(name)
  END Open;

  PROCEDURE Length*(file: INTEGER): INTEGER;
    VAR length: INTEGER;
  BEGIN
    length := -1;
    IF Header(file, head) THEN length := head[9] * SectorSize + head[10] - HeaderSize END;
    RETURN length
  END Length;

  PROCEDURE Read*(file, address, length: INTEGER): BOOLEAN;
    VAR src, position, count, block, index, tail: INTEGER;
      ok: BOOLEAN; byte: BYTE;
  BEGIN
    ok := Header(file, head); block := 0; index := -1;
    IF ok THEN ok := length = head[9] * SectorSize + head[10] - HeaderSize END;
    src := SYSTEM.ADR(head); position := HeaderSize;
    WHILE ok & (length > 0) DO
      tail := SectorSize;
      IF block = head[9] THEN tail := head[10] END;
      WHILE position < tail DO
        SYSTEM.GET(src + position, byte); SYSTEM.PUT(address, byte);
        INC(position); INC(address); DEC(length)
      END;
      INC(block); position := 0;
      IF length > 0 THEN
        IF block < Direct THEN count := head[24 + block]
        ELSE
          IF (block - Direct) DIV IndexEntries # index THEN
            index := (block - Direct) DIV IndexEntries;
            ok := Kernel.GetSector(head[12 + index], SYSTEM.ADR(extension))
          END;
          count := extension[(block - Direct) MOD IndexEntries]
        END;
        IF ok THEN ok := Kernel.GetSector(count, SYSTEM.ADR(page)) END;
        src := SYSTEM.ADR(page)
      END
    END;
    RETURN ok
  END Read;

  PROCEDURE Install*;
    VAR address: INTEGER; register: InstallIO;
  BEGIN
    address := installEntry; register := SYSTEM.VAL(InstallIO, address);
    register(Open, Length, Read)
  END Install;
END Files.
