MODULE NativeSmoke;
  IMPORT SYSTEM, Kernel, Files, Texts, Oberon, Native, O7ARMv6MP;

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
    ok := O7ARMv6MP.CompileFile(name, TRUE);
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
    Append(R, " PROCEDURE Run*; VAR x,y: REAL; callback: Callback; BEGIN NativeDep.Bump(1); callback := NativeDep.Bump; callback(1);");
    Append(R, " ASSERT(NativeDep.value = 42); NEW(p); p.k := NativeDep.value; x := FLT(p.k) / 4.0; y := x + 0.5; ASSERT(y = 11.0); ASSERT(FLOOR(-x) = -11);");
    Append(R, " SYSTEM.LOG(79); SYSTEM.LOG(75); SYSTEM.LOG(13) END Run;");
    Append(R, " PROCEDURE Check*; BEGIN base := p; ASSERT(base IS P); ASSERT(base.k = 42) END Check;");
    Append(R, " PROCEDURE Fail*; BEGIN ASSERT(NativeDep.value = 0) END Fail; END NativeDemo.");
    Files.Register(F)
  END StoreDemo;

  PROCEDURE InitLog;
    VAR T: Texts.Text;
  BEGIN NEW(T); Texts.Open(T, ""); Oberon.OpenLog(T)
  END InitLog;

BEGIN
  InitLog;
  Store("NativeDep.Mod", "MODULE NativeDep; TYPE Base*=RECORD k*:INTEGER END; Ref*=POINTER TO Base; VAR value*: INTEGER; PROCEDURE Bump*(x: INTEGER); BEGIN INC(value, x) END Bump; BEGIN value := 40 END NativeDep.");
  StoreDemo;
  Compile("NativeDep.Mod"); Compile("NativeDemo.Mod");
  Expect("NativeDemo.Run", 0);
  Kernel.Collect; Expect("NativeDemo.Check", 0);
  ShowLog;
  ASSERT(Native.Free("NativeDep") = Native.inUse);
  Expect("NativeDemo.Fail", Native.trap);
  ASSERT(Native.Free("NativeDemo") = 0);
  ASSERT(Native.Free("NativeDep") = 0);
  Expect("NativeDemo.Run", 0);
  ASSERT(Native.Free("NativeDemo") = 0);
  ASSERT(Native.Free("NativeDep") = 0);
  Store("NativeDep.Mod", "MODULE NativeDep; TYPE Base*=RECORD k*:INTEGER END; Ref*=POINTER TO Base; VAR value*, new*: INTEGER; PROCEDURE Bump*(x: INTEGER); BEGIN INC(value, x) END Bump; BEGIN value := 40 END NativeDep.");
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
