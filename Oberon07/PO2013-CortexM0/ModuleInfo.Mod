MODULE ModuleInfo;
  TYPE ModuleName* = ARRAY 32 OF CHAR;
    Command* = PROCEDURE;
    Module* = POINTER TO ModDesc;
    ModDesc* = RECORD
      name*: ModuleName;
      next*: Module;
      cmd*, ent*: INTEGER
    END;

  PROCEDURE StaticRoot* ["pocc_module_root"](): Module;
  PROCEDURE StaticCommand* ["pocc_module_command"]
    (number: INTEGER; VAR name: ModuleName): Command;
END ModuleInfo.
