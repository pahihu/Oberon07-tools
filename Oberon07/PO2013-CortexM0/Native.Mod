MODULE Native;  (*Executable modules produced by the on-disk Thumb compiler*)

  CONST missing* = 1; format* = 2; key* = 3; corrupt* = 4;
    command* = 5; cycle* = 6; space* = 7; inUse* = 8; relocation* = 9; trap* = 10;
    Slots* = 32;

  PROCEDURE Run* ["po_native_run"](name, command: ARRAY OF CHAR): INTEGER;
  PROCEDURE Free* ["po_native_free"](name: ARRAY OF CHAR): INTEGER;
  PROCEDURE ModuleName* ["po_native_module_name"]
    (slot: INTEGER; VAR name: ARRAY OF CHAR): BOOLEAN;
  PROCEDURE CommandName* ["po_native_command_name"]
    (module: ARRAY OF CHAR; entry: INTEGER; VAR name: ARRAY OF CHAR): BOOLEAN;
END Native.
