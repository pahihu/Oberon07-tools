MODULE FileDir; (*Project Oberon directory lookup used during native boot.*)
  IMPORT SYSTEM, Kernel;
  CONST DirectoryMark = 9B1EA38DH; Root = 29;
  TYPE Page = ARRAY Kernel.SectorSize DIV 4 OF INTEGER;
  VAR page: Page;

  PROCEDURE Compare(name: ARRAY OF CHAR; address: INTEGER): INTEGER;
    VAR i, difference: INTEGER; ch: CHAR;
  BEGIN
    i := 0; SYSTEM.GET(address, ch);
    WHILE (i < 31) & (i < LEN(name)) & (ch = name[i]) & (ch # 0X) DO
      INC(i); SYSTEM.GET(address + i, ch)
    END;
    IF i = LEN(name) THEN difference := -ORD(ch)
    ELSE difference := ORD(name[i]) - ORD(ch)
    END;
    RETURN difference
  END Compare;

  PROCEDURE Find*(name: ARRAY OF CHAR): INTEGER;
    VAR sector, found, i, count, comparison, depth: INTEGER;
  BEGIN
    sector := Root; found := 0; depth := 0;
    WHILE (sector # 0) & (found = 0) & (depth < 8) DO
      IF Kernel.GetSector(sector, SYSTEM.ADR(page)) & (page[0] = DirectoryMark) &
          (page[1] >= 0) & (page[1] <= 24) THEN
        sector := page[2]; count := page[1]; i := 0;
        WHILE i < count DO
          comparison := Compare(name, SYSTEM.ADR(page[16 + i * 10]));
          IF comparison = 0 THEN found := page[24 + i * 10]; i := count
          ELSIF comparison < 0 THEN i := count
          ELSE sector := page[25 + i * 10]; INC(i)
          END
        END
      ELSE sector := 0
      END;
      INC(depth)
    END;
    RETURN found
  END Find;
END FileDir.
