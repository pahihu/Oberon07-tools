MODULE CrossCompile;
  IMPORT Texts, Oberon, ORP;

  PROCEDURE Input ["po_cross_input"](): INTEGER;
  PROCEDURE Output ["po_cross_output"](ch: INTEGER);
  PROCEDURE Stop ["po_cross_exit"](status: INTEGER);

  PROCEDURE CompileList;
    VAR file: ARRAY 4096 OF CHAR; log: Texts.Reader;
      ch, i, position: INTEGER; c: CHAR; ok: BOOLEAN;
  BEGIN
    position := 0; ch := Input();
    WHILE ch >= 0 DO
      i := 0;
      WHILE (ch >= 0) & (ch # 10) DO
        IF i = LEN(file)-1 THEN Stop(2) END;
        file[i] := CHR(ch); INC(i); ch := Input()
      END;
      IF (i > 0) & (file[i-1] = 0DX) THEN DEC(i) END;
      IF i > 0 THEN
        file[i] := 0X; ok := ORP.CompileFile(file, TRUE);
        Texts.OpenReader(log, Oberon.Log, position); Texts.Read(log, c);
        WHILE ~log.eot DO
          IF c = 0DX THEN c := 0AX END;
          Output(ORD(c)); Texts.Read(log, c)
        END;
        position := Oberon.Log.len;
        IF ~ok THEN Stop(1) END
      END;
      IF ch >= 0 THEN ch := Input() END
    END
  END CompileList;

BEGIN CompileList
END CrossCompile.
