MODULE Modules;
  IMPORT SYSTEM, Files;
  CONST runEntry = 40000011H;
  TYPE Runner = PROCEDURE (name, command: ARRAY OF CHAR): INTEGER;

  PROCEDURE Run*(name, command: ARRAY OF CHAR): INTEGER;
    VAR run: Runner; address: INTEGER;
  BEGIN
    address := runEntry; run := SYSTEM.VAL(Runner, address);
    RETURN run(name, command)
  END Run;

  PROCEDURE Boot*;
    VAR status: INTEGER;
  BEGIN
    status := Run("NativeBoot", "Run");
    ASSERT(status = 0)
  END Boot;
BEGIN Files.Install
END Modules.
