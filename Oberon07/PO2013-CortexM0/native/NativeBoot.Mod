MODULE NativeBoot;
  IMPORT SYSTEM, Input, Modules;

  PROCEDURE Run*;
    VAR keys: SET; x, y, status: INTEGER;
  BEGIN
    Input.SetMouseLimits(1024, 768); Input.Mouse(keys, x, y);
    ASSERT((x >= 0) & (x < 1024)); ASSERT((y >= 0) & (y < 768));
    status := Modules.Run("Missing", "Run"); ASSERT(status = 1);
    SYSTEM.LOG(79); SYSTEM.LOG(75); SYSTEM.LOG(13)
  END Run;
END NativeBoot.
