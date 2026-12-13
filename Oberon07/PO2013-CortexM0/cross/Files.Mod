MODULE Files; (*Host backing store for the Project Oberon compiler.*)
  TYPE Stream = POINTER TO RECORD END;
    File* = POINTER TO RECORD
      stream: Stream;
      name: ARRAY 32 OF CHAR;
      length: INTEGER
    END;
    Rider* = RECORD
      eof*: BOOLEAN;
      res*: INTEGER;
      file: File;
      position: INTEGER
    END;

  PROCEDURE OpenRead ["po_cross_open"](name: ARRAY OF CHAR): Stream;
  PROCEDURE OpenTemp ["po_cross_temp"](): Stream;
  PROCEDURE HostLength ["po_cross_length"](stream: Stream): INTEGER;
  PROCEDURE HostGet ["po_cross_get"](stream: Stream; position: INTEGER): INTEGER;
  PROCEDURE HostPut ["po_cross_put"](stream: Stream; position, value: INTEGER);
  PROCEDURE Publish ["po_cross_publish"](stream: Stream; name: ARRAY OF CHAR);

  PROCEDURE Old*(name: ARRAY OF CHAR): File;
    VAR f: File; stream: Stream;
  BEGIN
    f := NIL; stream := OpenRead(name);
    IF stream # NIL THEN NEW(f); f.stream := stream; f.length := HostLength(stream) END;
    RETURN f
  END Old;

  PROCEDURE New*(name: ARRAY OF CHAR): File;
    VAR f: File;
  BEGIN
    NEW(f); f.stream := OpenTemp(); f.name := name; f.length := 0;
    RETURN f
  END New;

  PROCEDURE Register*(f: File);
  BEGIN Publish(f.stream, f.name)
  END Register;

  PROCEDURE Length*(f: File): INTEGER;
  BEGIN RETURN f.length
  END Length;

  PROCEDURE Set*(VAR r: Rider; f: File; position: INTEGER);
  BEGIN
    r.file := f; r.eof := FALSE; r.res := 0;
    IF f # NIL THEN
      IF position < 0 THEN position := 0
      ELSIF position > f.length THEN position := f.length
      END;
      r.position := position
    END
  END Set;

  PROCEDURE Pos*(VAR r: Rider): INTEGER;
  BEGIN RETURN r.position
  END Pos;

  PROCEDURE Base*(VAR r: Rider): File;
  BEGIN RETURN r.file
  END Base;

  PROCEDURE ReadByte*(VAR r: Rider; VAR b: BYTE);
    VAR ch: INTEGER;
  BEGIN
    ch := HostGet(r.file.stream, r.position);
    IF ch < 0 THEN r.eof := TRUE; b := 0 ELSE b := ch; INC(r.position) END
  END ReadByte;

  PROCEDURE Read*(VAR r: Rider; VAR ch: CHAR);
    VAR b: BYTE;
  BEGIN ReadByte(r, b); ch := CHR(b)
  END Read;

  PROCEDURE ReadInt*(VAR r: Rider; VAR x: INTEGER);
    VAR b0, b1, b2, b3: BYTE;
  BEGIN
    ReadByte(r, b0); ReadByte(r, b1); ReadByte(r, b2); ReadByte(r, b3);
    x := LSL(b3, 24) + LSL(b2, 16) + LSL(b1, 8) + b0
  END ReadInt;

  PROCEDURE ReadString*(VAR r: Rider; VAR x: ARRAY OF CHAR);
    VAR i: INTEGER; ch: CHAR;
  BEGIN
    i := 0; Read(r, ch);
    WHILE ch # 0X DO
      IF i < LEN(x) - 1 THEN x[i] := ch; INC(i) END;
      Read(r, ch)
    END;
    x[i] := 0X
  END ReadString;

  PROCEDURE ReadNum*(VAR r: Rider; VAR x: INTEGER);
    VAR n, y: INTEGER; b: BYTE;
  BEGIN
    n := 32; y := 0; ReadByte(r, b);
    WHILE b >= 80H DO y := ROR(y + b - 80H, 7); DEC(n, 7); ReadByte(r, b) END;
    IF n <= 4 THEN x := ROR(y + b MOD 10H, 4) ELSE x := ASR(ROR(y + b, 7), n - 7) END
  END ReadNum;

  PROCEDURE WriteByte*(VAR r: Rider; x: BYTE);
  BEGIN
    HostPut(r.file.stream, r.position, x); INC(r.position);
    IF r.position > r.file.length THEN r.file.length := r.position END
  END WriteByte;

  PROCEDURE Write*(VAR r: Rider; ch: CHAR);
  BEGIN WriteByte(r, ORD(ch))
  END Write;

  PROCEDURE WriteInt*(VAR r: Rider; x: INTEGER);
    VAR i: INTEGER;
  BEGIN
    FOR i := 0 TO 3 DO WriteByte(r, x MOD 100H); x := ASR(x, 8) END
  END WriteInt;

  PROCEDURE WriteString*(VAR r: Rider; x: ARRAY OF CHAR);
    VAR i: INTEGER;
  BEGIN
    i := 0; WHILE x[i] # 0X DO Write(r, x[i]); INC(i) END;
    Write(r, 0X)
  END WriteString;

  PROCEDURE WriteNum*(VAR r: Rider; x: INTEGER);
  BEGIN
    WHILE (x < -40H) OR (x >= 40H) DO WriteByte(r, x MOD 80H + 80H); x := ASR(x, 7) END;
    WriteByte(r, x MOD 80H)
  END WriteNum;
END Files.
