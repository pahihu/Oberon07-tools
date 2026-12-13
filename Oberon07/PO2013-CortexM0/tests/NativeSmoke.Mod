MODULE NativeSmoke;
  IMPORT SYSTEM, Kernel, Files, Texts, Oberon, Native, ORP;

  PROCEDURE Print(s: ARRAY OF CHAR);
    VAR i: INTEGER;
  BEGIN
    i := 0;
    WHILE s[i] # 0X DO SYSTEM.PUT(0E0000000H, ORD(s[i])); INC(i) END;
    SYSTEM.PUT(0E0000000H, 10)
  END Print;

  PROCEDURE ShowLog;
    VAR R: Texts.Reader; ch: CHAR;
  BEGIN
    Texts.OpenReader(R, Oberon.Log, 0); Texts.Read(R, ch);
    WHILE ~R.eot DO
      IF ch = 0DX THEN ch := 0AX END;
      SYSTEM.PUT(0E0000000H, ORD(ch)); Texts.Read(R, ch)
    END
  END ShowLog;

  PROCEDURE Append(VAR R: Files.Rider; source: ARRAY OF CHAR);
    VAR i: INTEGER;
  BEGIN
    i := 0;
    WHILE source[i] # 0X DO Files.Write(R, source[i]); INC(i) END
  END Append;

  PROCEDURE Store(name, source: ARRAY OF CHAR);
    VAR F: Files.File; R: Files.Rider;
  BEGIN
    F := Files.New(name); Files.Set(R, F, 0); Append(R, source);
    Files.Register(F)
  END Store;

  PROCEDURE Compile(name: ARRAY OF CHAR);
    VAR ok: BOOLEAN;
  BEGIN
    ok := ORP.CompileFile(name, TRUE);
    IF ~ok THEN ShowLog END; ASSERT(ok)
  END Compile;

  PROCEDURE Expect(command: ARRAY OF CHAR; expected: INTEGER);
    VAR actual: INTEGER;
  BEGIN
    Oberon.Call(command, actual);
    IF actual # expected THEN
      Print(command); SYSTEM.PUT(0D0000020H, actual); ShowLog
    END;
    ASSERT(actual = expected)
  END Expect;

  PROCEDURE StoreDemo;
    VAR F: Files.File; R: Files.Rider;
  BEGIN
    F := Files.New("NativeDemo.Mod"); Files.Set(R, F, 0);
    Append(R, "MODULE NativeDemo; IMPORT SYSTEM, NativeDep; TYPE P=POINTER TO R; R=RECORD (NativeDep.Base) END; Callback=PROCEDURE(x: INTEGER); VAR p: P; base: NativeDep.Ref;");
    Append(R, " PROCEDURE Run*; VAR x,y: REAL; callback: Callback; i: INTEGER; BEGIN NativeDep.Bump(1); callback := NativeDep.Bump; callback(1);");
    Append(R, " i:=699; ASSERT(NativeDep.mark = 51X); ASSERT(NativeDep.band[i]=58X);");
    Append(R, " ASSERT(NativeDep.value = 42); NEW(p); p.k := NativeDep.value; x := FLT(p.k) / 4.0; y := x + 0.5; ASSERT(y = 11.0); ASSERT(FLOOR(-x) = -11);");
    Append(R, " SYSTEM.LOG(79); SYSTEM.LOG(75); SYSTEM.LOG(13) END Run;");
    Append(R, " PROCEDURE Check*; VAR ok: BOOLEAN; BEGIN base := p; ASSERT(base IS P);");
    Append(R, " ok := FALSE; CASE base OF P: ok := base.k = 42 END; ASSERT(ok) END Check;");
    Append(R, " PROCEDURE Fail*; BEGIN ASSERT(NativeDep.value = 0) END Fail; END NativeDemo.");
    Files.Register(F)
  END StoreDemo;

  PROCEDURE StoreDep(changed: BOOLEAN);
    VAR F: Files.File; R: Files.Rider; i: INTEGER; name: ARRAY 5 OF CHAR;
  BEGIN
    F := Files.New("NativeDep.Mod"); Files.Set(R, F, 0);
    Append(R, "MODULE NativeDep; TYPE Base*=RECORD k*:INTEGER END; Ref*=POINTER TO Base;");
    Append(R, "VAR padding: ARRAY 70000 OF BYTE;");
    (* Give the references below export indices beyond the old 8-bit limit. *)
    name := "v000";
    FOR i := 0 TO 269 DO
      name[1] := CHR(ORD("0") + i DIV 100);
      name[2] := CHR(ORD("0") + i DIV 10 MOD 10);
      name[3] := CHR(ORD("0") + i MOD 10);
      Append(R, name); Append(R, "*: BYTE;")
    END;
    Append(R, " value*");
    IF changed THEN Append(R, ", new*") END;
    Append(R, ": INTEGER; mark*: CHAR; band*: ARRAY 700 OF CHAR;");
    Append(R, "PROCEDURE Bump*(x: INTEGER); BEGIN INC(value, x) END Bump;");
    Append(R, "BEGIN value := 40; mark := 51X; band[699] := 58X END NativeDep.");
    Files.Register(F)
  END StoreDep;

  PROCEDURE FillTable;
    VAR i: INTEGER; name: ARRAY 32 OF CHAR; filename: ARRAY 32 OF CHAR;
      F: Files.File; R: Files.Rider;
  BEGIN
    FOR i := 0 TO Native.Slots - 2 DO
      name := "Pad00"; name[3] := CHR(ORD("0") + i DIV 10); name[4] := CHR(ORD("0") + i MOD 10);
      filename := name; filename[5] := "."; filename[6] := "M"; filename[7] := "o";
      filename[8] := "d"; filename[9] := 0X;
      F := Files.New(filename); Files.Set(R, F, 0);
      Append(R, "MODULE "); Append(R, name); Append(R, "; END ");
      Append(R, name); Append(R, "."); Files.Register(F); Compile(filename);
      IF i < Native.Slots - 2 THEN ASSERT(Native.Run(name, "") = 0) END
    END
  END FillTable;

  PROCEDURE CheckImportLimit;
    VAR F: Files.File; R: Files.Rider; ok: BOOLEAN;
  BEGIN
    F := Files.New("ManyImports.Mod"); Files.Set(R, F, 0);
    Append(R, "MODULE ManyImports; IMPORT SYSTEM,Pad00,Pad01,Pad02,Pad03,Pad04,Pad05,Pad06,Pad07,");
    Append(R, "Pad08,Pad09,Pad10,Pad11,Pad12,Pad13,Pad14; END ManyImports.");
    Files.Register(F); Compile("ManyImports.Mod");
    F := Files.New("TooMany.Mod"); Files.Set(R, F, 0);
    Append(R, "MODULE TooMany; IMPORT SYSTEM,Pad00,Pad01,Pad02,Pad03,Pad04,Pad05,Pad06,Pad07,");
    Append(R, "Pad08,Pad09,Pad10,Pad11,Pad12,Pad13,Pad14,Pad15; END TooMany.");
    Files.Register(F); ok := ORP.CompileFile("TooMany.Mod", TRUE);
    ASSERT(~ok); ASSERT(Files.Old("TooMany.rm0") = NIL)
  END CheckImportLimit;

  PROCEDURE CheckCaseLimit;
    VAR ok: BOOLEAN;
  BEGIN
    Store("BadCase.Mod", "MODULE BadCase; VAR n: INTEGER; BEGIN CASE n OF 0: n := 1 END END BadCase.");
    ok := ORP.CompileFile("BadCase.Mod", TRUE);
    ASSERT(~ok); ASSERT(Files.Old("BadCase.rm0") = NIL)
  END CheckCaseLimit;

  PROCEDURE CheckRelocationDistance;
    VAR F: Files.File; R: Files.Rider; i: INTEGER;
  BEGIN
    F := Files.New("FarCalls.Mod"); Files.Set(R, F, 0);
    Append(R, "MODULE FarCalls; IMPORT NativeDep; PROCEDURE Run*; VAR i: INTEGER;");
    Append(R, "BEGIN NativeDep.Bump(0); i := 0;");
    FOR i := 1 TO 1600 DO Append(R, "INC(i);") END;
    Append(R, "NativeDep.Bump(i); ASSERT(NativeDep.value = 1642) END Run; END FarCalls.");
    Files.Register(F); Compile("FarCalls.Mod");
    Expect("FarCalls.Run", 0); ASSERT(Native.Free("FarCalls") = 0)
  END CheckRelocationDistance;

  PROCEDURE InitLog;
    VAR T: Texts.Text;
  BEGIN NEW(T); Texts.Open(T, ""); Oberon.OpenLog(T)
  END InitLog;

  PROCEDURE CheckCrossBuild;
  BEGIN
    IF Files.Old("CrossCheck.rm0") # NIL THEN
      Expect("CrossCheck.Run", 0);
      ASSERT(Native.Free("CrossCheck") = 0);
      ASSERT(Native.Free("CrossDep") = 0);
      ASSERT(Native.Free("Input") = 0);
      ASSERT(Native.Free("Thumb") = 0);
      Compile("Thumb.Mod"); Compile("Input.Mod");
      Compile("CrossDep.Mod"); Compile("CrossCheck.Mod");
      Expect("CrossCheck.Run", 0);
      ASSERT(Native.Free("CrossCheck") = 0);
      ASSERT(Native.Free("CrossDep") = 0);
      ASSERT(Native.Free("Input") = 0);
      ASSERT(Native.Free("Thumb") = 0);
      Print("Host-built Thumb, Input and cross-module calls PASS")
    END
  END CheckCrossBuild;

BEGIN
  InitLog; CheckCrossBuild; FillTable; CheckImportLimit; CheckCaseLimit;
  StoreDep(FALSE);
  StoreDemo;
  Compile("NativeDep.Mod"); Compile("NativeDemo.Mod");
  Expect("NativeDemo.Run", 0);
  ASSERT(Native.Run("Pad53", "") = Native.space);
  ASSERT(Native.Free("Pad00") = 0);
  Kernel.Collect; Expect("NativeDemo.Check", 0);
  CheckRelocationDistance;
  ShowLog;
  ASSERT(Native.Free("NativeDep") = Native.inUse);
  Expect("NativeDemo.Fail", Native.trap);
  ASSERT(Native.Free("NativeDemo") = 0);
  ASSERT(Native.Free("NativeDep") = 0);
  Expect("NativeDemo.Run", 0);
  ASSERT(Native.Free("NativeDemo") = 0);
  ASSERT(Native.Free("NativeDep") = 0);
  StoreDep(TRUE);
  Compile("NativeDep.Mod");
  Expect("NativeDemo.Run", Native.key);
  Compile("NativeDemo.Mod");
  Expect("NativeDemo.Run", 0);
  Store("NativeHalf.Mod", "MODULE NativeHalf; VAR n: INTEGER; BEGIN ASSERT(n # 0) END NativeHalf.");
  Compile("NativeHalf.Mod");
  ASSERT(Native.Run("NativeHalf", "") = Native.trap);
  ASSERT(Native.Free("NativeHalf") = Native.missing);
  Store("Legacy.rm0", "RISC5 machine code has a different object signature.");
  Expect("Legacy.Run", Native.format);
  Print("Cortex-M0 native compiler and loader PASS");
  SYSTEM.PUT(0F0000000H, 0)
END NativeSmoke.
