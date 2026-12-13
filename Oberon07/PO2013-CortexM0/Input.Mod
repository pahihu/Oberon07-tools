MODULE Input;  (*Thumbulator console keyboard and live Fenster pointer*)
  IMPORT SYSTEM;
  CONST console = 0E0000004H; ready = 0E0000008H; event = 0E0000010H;
    query = 0E2F00000H; response = 0E2F00010H;
  VAR width, height, pending: INTEGER;
    waiting: BOOLEAN;

  PROCEDURE Position(VAR hostButtons, x, y: INTEGER);
  BEGIN
    SYSTEM.PUT(query, 4); SYSTEM.GET(response, hostButtons);
    SYSTEM.PUT(query, 5); SYSTEM.GET(response, x);
    SYSTEM.PUT(query, 6); SYSTEM.GET(response, y)
  END Position;

  PROCEDURE Available*(): INTEGER;
    VAR status, kind: INTEGER;
  BEGIN
    SYSTEM.GET(ready, status);
    WHILE ~waiting & (status # 0) DO
      SYSTEM.GET(event, kind); SYSTEM.GET(console, pending);
      waiting := kind = 0; SYSTEM.GET(ready, status)
    END;
    RETURN ORD(waiting)
  END Available;

  PROCEDURE Read*(VAR ch: CHAR);
  BEGIN
    WHILE Available() = 0 DO END;
    IF pending = 10 THEN pending := 13 END;
    ch := CHR(pending MOD 256); waiting := FALSE
  END Read;

  PROCEDURE Mouse*(VAR keys: SET; VAR x, y: INTEGER);
    VAR buttons: INTEGER;
  BEGIN
    Position(buttons, x, y);
    keys := {};
    IF ODD(buttons) THEN INCL(keys, 2) END;             (*left*)
    IF ODD(buttons DIV 2) THEN INCL(keys, 1) END;       (*middle*)
    IF ODD(buttons DIV 4) THEN INCL(keys, 0) END;       (*right*)
    IF x < 0 THEN x := 0 ELSIF x >= width THEN x := width - 1 END;
    IF y < 0 THEN y := 0 ELSIF y >= height THEN y := height - 1 END;
    y := height - 1 - y
  END Mouse;

  PROCEDURE SetMouseLimits*(w, h: INTEGER);
  BEGIN width := w; height := h
  END SetMouseLimits;
END Input.
