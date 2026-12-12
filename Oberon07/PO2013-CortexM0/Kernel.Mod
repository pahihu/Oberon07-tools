MODULE Kernel;  (*Project Oberon sector map, adapted for Thumbulator*)
  CONST SectorLength* = 1024;
    SectorCount* = 10000H; (*64 MiB Oberon filesystem*)

  VAR NofSectors*: INTEGER;
    clock: INTEGER;
    sectorMap: ARRAY SectorCount DIV 32 OF SET;

  PROCEDURE Transfer ["po_disk"](offset, address: INTEGER; write: BOOLEAN);
  PROCEDURE Time* ["po_millis"](): INTEGER;
  PROCEDURE Collect* ["po_collect"];
  PROCEDURE Live* ["po_live"](address: INTEGER): BOOLEAN;
  PROCEDURE HeapUsed* ["po_heap_used"](): INTEGER;
  PROCEDURE HeapSize* ["po_heap_size"](): INTEGER;
  PROCEDURE Stop ["po_stop"](reason: ARRAY OF CHAR);

  PROCEDURE Index(sec: INTEGER): INTEGER;
  BEGIN
    ASSERT((sec > 0) & (sec MOD 29 = 0) & (sec DIV 29 < SectorCount));
    RETURN sec DIV 29
  END Index;

  PROCEDURE MarkSector*(sec: INTEGER);
  BEGIN sec := Index(sec); INCL(sectorMap[sec DIV 32], sec MOD 32); INC(NofSectors)
  END MarkSector;

  PROCEDURE FreeSector*(sec: INTEGER);
  BEGIN sec := Index(sec); EXCL(sectorMap[sec DIV 32], sec MOD 32); DEC(NofSectors)
  END FreeSector;

  PROCEDURE AllocSector*(hint: INTEGER; VAR sec: INTEGER);
    VAR s, start: INTEGER; busy: BOOLEAN;
  BEGIN
    s := hint DIV 29; start := s;
    REPEAT
      INC(s); IF s = SectorCount THEN s := 0 END;
      busy := s MOD 32 IN sectorMap[s DIV 32];
      IF busy & (s = start) THEN Stop("disk full") END
    UNTIL ~busy;
    MarkSector(s * 29); sec := s * 29
  END AllocSector;

  PROCEDURE GetSector*(src, dst: INTEGER);
  BEGIN Transfer(Index(src) * SectorLength, dst, FALSE)
  END GetSector;

  PROCEDURE PutSector*(dst, src: INTEGER);
  BEGIN Transfer(Index(dst) * SectorLength, src, TRUE)
  END PutSector;

  PROCEDURE Clock*(): INTEGER;
  BEGIN RETURN clock
  END Clock;

  PROCEDURE SetClock*(dt: INTEGER);
  BEGIN clock := dt
  END SetClock;

  PROCEDURE Init*;
    VAR i: INTEGER;
  BEGIN
    NofSectors := 0; sectorMap[0] := {0 .. 31}; sectorMap[1] := {0 .. 31};
    FOR i := 2 TO SectorCount DIV 32 - 1 DO sectorMap[i] := {} END
  END Init;
END Kernel.
