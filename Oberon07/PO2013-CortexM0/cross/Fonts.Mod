MODULE Fonts; (*The host compiler keeps font names when reading Oberon texts.*)
  TYPE Font* = POINTER TO RECORD name*: ARRAY 32 OF CHAR END;
  VAR Default*: Font;

  PROCEDURE This*(name: ARRAY OF CHAR): Font;
    VAR font: Font;
  BEGIN NEW(font); font.name := name; RETURN font
  END This;

BEGIN Default := This("Oberon10.Scn.Fnt")
END Fonts.
