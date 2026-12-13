MODULE CrossDep;
  TYPE Base*=RECORD n*: INTEGER END;
    BasePtr*=POINTER TO Base;
  VAR total*: INTEGER;
  PROCEDURE Add*(amount: INTEGER);
  BEGIN INC(total, amount)
  END Add;
END CrossDep.
