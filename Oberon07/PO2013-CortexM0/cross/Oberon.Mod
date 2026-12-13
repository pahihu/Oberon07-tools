MODULE Oberon;
  IMPORT Texts;
  VAR Log*: Texts.Text;
    Par*: RECORD text*: Texts.Text; pos*: INTEGER END;

  PROCEDURE GetSelection*(VAR text: Texts.Text; VAR beg, end, time: INTEGER);
  BEGIN text := NIL; beg := 0; end := 0; time := -1
  END GetSelection;

BEGIN NEW(Log); Texts.Open(Log, "")
END Oberon.
