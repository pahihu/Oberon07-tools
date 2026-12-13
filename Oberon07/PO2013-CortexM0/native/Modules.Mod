MODULE Modules;
  IMPORT SYSTEM, Files;
  CONST Slots* = 55; missing* = 1; command* = 5; inUse* = 8;
    runEntry = 40000011H;
    freeEntry = 40000051H; moduleNameEntry = 40000059H;
    commandNameEntry = 40000061H;
    lookupEntry = 40000071H; addressEntry = 40000079H;
  TYPE ModuleName* = ARRAY 32 OF CHAR;
    Module* = POINTER TO ModDesc; ModDesc = RECORD END;
    Command* = PROCEDURE;
    Runner = PROCEDURE (name, command: ARRAY OF CHAR): INTEGER;
    Releaser = PROCEDURE (name: ARRAY OF CHAR): INTEGER;
    ReadModuleName = PROCEDURE (slot: INTEGER; VAR name: ARRAY OF CHAR): BOOLEAN;
    ReadCommandName = PROCEDURE (module: ARRAY OF CHAR; index: INTEGER; VAR name: ModuleName): BOOLEAN;
    Lookup = PROCEDURE (name: ARRAY OF CHAR): Module;
    CommandAddress = PROCEDURE (module: Module; name: ARRAY OF CHAR): Command;

  PROCEDURE Run*(name, command: ARRAY OF CHAR): INTEGER;
    VAR run: Runner; address: INTEGER;
  BEGIN
    address := runEntry; run := SYSTEM.VAL(Runner, address);
    RETURN run(name, command)
  END Run;

  PROCEDURE Free*(name: ARRAY OF CHAR): INTEGER;
    VAR release: Releaser; address: INTEGER;
  BEGIN
    address := freeEntry; release := SYSTEM.VAL(Releaser, address);
    RETURN release(name)
  END Free;

  PROCEDURE Name*(slot: INTEGER; VAR name: ModuleName): BOOLEAN;
    VAR read: ReadModuleName; address: INTEGER;
  BEGIN
    address := moduleNameEntry; read := SYSTEM.VAL(ReadModuleName, address);
    RETURN read(slot, name)
  END Name;

  PROCEDURE CommandName*(module: ARRAY OF CHAR; index: INTEGER; VAR name: ModuleName): BOOLEAN;
    VAR read: ReadCommandName; address: INTEGER;
  BEGIN
    address := commandNameEntry; read := SYSTEM.VAL(ReadCommandName, address);
    RETURN read(module, index, name)
  END CommandName;

  PROCEDURE Load*(name: ARRAY OF CHAR; VAR module: Module);
    VAR lookup: Lookup; address: INTEGER;
  BEGIN
    address := lookupEntry; lookup := SYSTEM.VAL(Lookup, address);
    module := lookup(name)
  END Load;

  PROCEDURE ThisCommand*(module: Module; name: ARRAY OF CHAR): Command;
    VAR find: CommandAddress; address: INTEGER;
  BEGIN
    address := addressEntry; find := SYSTEM.VAL(CommandAddress, address);
    RETURN find(module, name)
  END ThisCommand;

  PROCEDURE Boot*;
    VAR status: INTEGER;
  BEGIN
    status := Run("System", "Start");
    ASSERT(status = 0)
  END Boot;

BEGIN Files.Install
END Modules.
