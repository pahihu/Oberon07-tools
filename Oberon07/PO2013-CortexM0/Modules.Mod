MODULE Modules;  (*Statically linked Cortex-M0 catalog*)
  IMPORT ModuleInfo;
  TYPE Module* = ModuleInfo.Module;
    Command* = ModuleInfo.Command;
  VAR root*: Module;
    res*: INTEGER;

  PROCEDURE Load*(name: ARRAY OF CHAR; VAR mod: Module);
  BEGIN
    mod := root;
    WHILE (mod # NIL) & (mod.name # name) DO mod := mod.next END;
    IF mod = NIL THEN mod := ModuleInfo.DiskLoad(name) END;
    IF mod = NIL THEN res := ModuleInfo.DiskStatus() ELSE res := 0 END
  END Load;

  PROCEDURE CommandAt*(number: INTEGER; VAR name: ModuleInfo.ModuleName): Command;
  BEGIN RETURN ModuleInfo.StaticCommand(number, name)
  END CommandAt;

  PROCEDURE ThisCommand*(mod: Module; name: ARRAY OF CHAR): Command;
    VAR i: INTEGER; p: Command; found: ModuleInfo.ModuleName;
  BEGIN
    p := NIL;
    IF mod # NIL THEN
      i := mod.cmd;
      WHILE (p = NIL) & (i < mod.ent) DO
        p := CommandAt(i, found);
        IF found # name THEN p := NIL END;
        INC(i)
      END
    END;
    IF p = NIL THEN res := 5 ELSE res := 0 END;
    RETURN p
  END ThisCommand;

BEGIN
  root := ModuleInfo.StaticRoot()
END Modules.
