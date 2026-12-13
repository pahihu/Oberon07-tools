MODULE CrossCheck;
  IMPORT SYSTEM, Thumb, Input, CrossDep;
  TYPE Derived=RECORD (CrossDep.Base) END;
    DerivedPtr=POINTER TO Derived;
  PROCEDURE Run*;
    VAR p: DerivedPtr; base: CrossDep.BasePtr; code: ARRAY 4 OF INTEGER;
      pc, x, y: INTEGER; keys: SET;
  BEGIN
    NEW(p); base := p; p.n := 42; CrossDep.Add(p.n);
    ASSERT(base IS DerivedPtr); ASSERT(CrossDep.total = 42);
    pc := 0; Thumb.EmitBL(code, pc, 0); Thumb.EmitBL(code, pc, -2);
    ASSERT(pc = 4); ASSERT(code[0] = 0F000H); ASSERT(code[1] = 0F800H);
    ASSERT(code[2] = 0F7FFH); ASSERT(code[3] = 0FFFEH);
    Input.SetMouseLimits(1024, 768); Input.Mouse(keys, x, y);
    ASSERT((x >= 0) & (x < 1024)); ASSERT((y >= 0) & (y < 768));
    SYSTEM.LOG(79); SYSTEM.LOG(75); SYSTEM.LOG(13)
  END Run;
END CrossCheck.
