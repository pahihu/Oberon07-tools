MODULE OCGMake;
(* GNU make build description for a successfully translated import graph. *)
IMPORT ORS, Files := Files07, Args, OCGBuild, OCGFiles, Target := OCGTarget;
VAR R: Files.Rider;
PROCEDURE Write(s: ARRAY OF CHAR);
  VAR i: INTEGER;
BEGIN i := 0; WHILE s[i] # 0X DO Files.Write(R, s[i]); INC(i) END END Write;
PROCEDURE Ln;
BEGIN Files.Write(R, 0AX) END Ln;
PROCEDURE Line(s: ARRAY OF CHAR);
BEGIN Write(s); Ln END Line;
PROCEDURE Tab;
BEGIN Files.Write(R, 9X) END Tab;
PROCEDURE Path(s: ARRAY OF CHAR);
  VAR i: INTEGER; ch: CHAR;
BEGIN i := 0;
  WHILE s[i] # 0X DO ch := s[i];
    IF ch = "$" THEN Write("$$")
    ELSE
      IF (ch = " ") OR (ch = 9X) OR (ch = "#") OR (ch = "\") THEN Files.Write(R, "\") END;
      Files.Write(R, ch)
    END; INC(i)
  END
END Path;
PROCEDURE Quoted(s: ARRAY OF CHAR);
  VAR i: INTEGER; ch: CHAR;
BEGIN Files.Write(R, "'"); i := 0;
  WHILE s[i] # 0X DO ch := s[i];
    IF ch = "'" THEN Write("'\''")
    ELSIF ch = "$" THEN Write("$$")
    ELSIF ch = "#" THEN Write("\#")
    ELSE Files.Write(R, ch) END;
    INC(i)
  END;
  Files.Write(R, "'")
END Quoted;
PROCEDURE DependencyHeaders(first, p: OCGBuild.Node);
  VAR edge: OCGBuild.Edge; q: OCGBuild.Node;
BEGIN IF ~p.listed THEN p.listed := TRUE;
  Write(" "); Write(p.name); Write(".h"); edge := p.imports;
  WHILE edge # NIL DO q := first;
    WHILE (q # NIL) & (q.name # edge.name) DO q := q.next END;
    IF q # NIL THEN DependencyHeaders(first, q) END;
    edge := edge.next
  END
END END DependencyHeaders;
PROCEDURE SharedVariables;
BEGIN
  Line("OCG_TRIPLE := $(shell $(CC) -dumpmachine)");
  Line("OCG_SHARED_CFLAGS := -fPIC");
  Line("ifneq ($(strip $(findstring mingw,$(OCG_TRIPLE))$(findstring cygwin,$(OCG_TRIPLE))),)");
  Line("SHLIB_EXT := .dll"); Line("EXEEXT ?= .exe");
  Line("OCG_SHARED_CFLAGS :=");
  Line("ocg_shared_link = -shared -Wl,--export-all-symbols,--enable-runtime-pseudo-reloc");
  Line("OCG_SHARED_SEARCH :=");
  Line("else ifneq ($(findstring darwin,$(OCG_TRIPLE)),)");
  Line("SHLIB_EXT := .dylib");
  Line("ocg_shared_link = -dynamiclib -Wl,-install_name,@rpath/$(@F)");
  Line("OCG_SHARED_SEARCH := -Wl,-rpath,@loader_path");
  Line("else");
  Line("SHLIB_EXT := .so");
  Line("ocg_shared_link = -shared -Wl,-z,defs,-soname,$(@F)");
  Line("OCG_SHARED_SEARCH := -Wl,-rpath,'$$ORIGIN'");
  Line("endif");
  Line("OCG_SHARED_HEADER := $(subst $(ocg_space),\$(ocg_space),$(OCG_RUNTIME_PATH))/ocg_shared.h");
  Line("OCG_STACK_RUNTIME ?= $(filter ocg_stack_runtime.shared.o,$(OBJECTS))");
  Line("SUPPORT_OBJS := $(EXTRA_OBJS) $(OCG_STACK_RUNTIME)");
  Line("SUPPORT_LIB := $(if $(strip $(SUPPORT_OBJS)),libocg_support$(SHLIB_EXT))");
  Line("ifneq ($(SUPPORT_LIB),)");
  Line("$(SUPPORT_LIB): $(SUPPORT_OBJS)");
  Tab; Line("$(CC) $(OCG_TARGET_FLAGS) $(LDFLAGS) $(ocg_shared_link) -o $@ $^ $(LDLIBS) $(OCG_STACK_LIBS)");
  Line("endif")
END SharedVariables;

(* Generated headers can use types owned by a transitive import. *)
PROCEDURE SharedImports(first, node: OCGBuild.Node);
  VAR edge: OCGBuild.Edge; dependency: OCGBuild.Node;
BEGIN
  edge := node.imports;
  WHILE edge # NIL DO
    dependency := first;
    WHILE dependency.name # edge.name DO dependency := dependency.next END;
    IF ~dependency.listed THEN
      dependency.listed := TRUE; Write(" lib"); Write(dependency.name); Write("$(SHLIB_EXT)");
      SharedImports(first, dependency)
    END;
    edge := edge.next
  END
END SharedImports;

PROCEDURE SharedRules(first: OCGBuild.Node; program: BOOLEAN);
  VAR p, q: OCGBuild.Node;
BEGIN
  p := first;
  WHILE p # NIL DO
    q := first; WHILE q # NIL DO q.listed := FALSE; q := q.next END;
    IF program & (p.next = NIL) THEN Write("$(TARGET)")
    ELSE Write("lib"); Write(p.name); Write("$(SHLIB_EXT)") END;
    Write(": "); Write(p.name); Write(".shared.o");
    SharedImports(first, p);
    Line(" $(SUPPORT_LIB)");
    Tab; Write("$(CC) $(OCG_TARGET_FLAGS) $(LDFLAGS)");
    IF ~(program & (p.next = NIL)) THEN Write(" $(ocg_shared_link)") END;
    Line(" $(OCG_SHARED_SEARCH) -o $@ $^ $(LDLIBS)");
    p := p.next
  END;
  Line("%.shared.o: %.c");
  Tab; Line("$(CC) $(CPPFLAGS) $(OCG_RUNTIME_CPPFLAGS) $(OCG_TARGET_FLAGS) -I$(call ocg_shell_quote,$(OCG_RUNTIME_PATH)) $(CFLAGS) $(OCG_SHARED_CFLAGS) -MMD -MP -c $< -o $@")
END SharedRules;

PROCEDURE WriteMakefile*(first: OCGBuild.Node; rootArg, flags: ARRAY OF CHAR; shared, program: BOOLEAN);
  VAR p, q, root: OCGBuild.Node; name: ARRAY 80 OF CHAR;
    exe: ARRAY 256 OF CHAR; arg: ARRAY 320 OF CHAR; objSuffix: ARRAY 12 OF CHAR;
    file: Files.File; i, j: INTEGER; stack: BOOLEAN;
BEGIN IF first # NIL THEN
  IF shared THEN objSuffix := ".shared.o" ELSE objSuffix := ".o" END;
  root := first; stack := root.stackCheck;
  WHILE root.next # NIL DO root := root.next; stack := stack OR root.stackCheck END;
  stack := stack & (Target.Cortex = 0);
  COPY(root.name, name); i := 0; WHILE name[i] # 0X DO INC(i) END;
  name[i] := "."; name[i+1] := "m"; name[i+2] := "k"; name[i+3] := 0X;
  file := Files.New(name);
  IF file = NIL THEN ORS.Mark("cannot create generated makefile")
  ELSE Files.Set(R, file, 0);
    Line("# Generated by ORPC /b. GNU make and a GCC-compatible C compiler.");
    Line(".DEFAULT_GOAL := all"); Line(".SUFFIXES:");
    IF Target.ArmLinux OR (Target.Cortex # 0) THEN
      IF Target.ArmLinux THEN Line("CROSS_COMPILE ?= arm-linux-gnueabi-")
      ELSE Line("CROSS_COMPILE ?= arm-none-eabi-")
      END;
      Line("ifeq ($(origin CC),default)"); Line("CC = $(CROSS_COMPILE)gcc"); Line("endif");
      Line("CC ?= $(CROSS_COMPILE)gcc")
    ELSE Line("CC ?= cc")
    END;
    IF Target.Cortex = 0 THEN
      Line("CFLAGS ?= -O2 -std=c11"); Line("LDFLAGS ?=");
      IF Target.ArmLinux THEN Line("OCG_TARGET_FLAGS := -march=armv5te -marm -mfloat-abi=soft")
      ELSE Line("OCG_TARGET_FLAGS :=")
      END
    ELSE
      Line("CFLAGS ?= -O2 -std=gnu11 -fomit-frame-pointer");
      Write("OCG_TARGET_FLAGS := -mcpu=cortex-m");
      IF Target.Cortex = 1 THEN Write("0") ELSE Files.Write(R, CHR(ORD("0")+Target.Cortex)) END;
      Write(" -mthumb -mfloat-abi=soft -ffunction-sections -fdata-sections -DOCG_CORTEX_M=");
      Files.Write(R, CHR(ORD("0")+Target.Cortex)); Ln;
      Line("LDFLAGS ?= -nostartfiles --specs=nosys.specs -Wl,--gc-sections");
      Line("LDSCRIPT ?="); Line("STARTUP_OBJS ?="); Line("ASFLAGS ?=")
    END;
    Line("CPPFLAGS ?="); Line("LDLIBS ?= -lm");
    IF ~shared THEN Line("EXEEXT ?=") END;
    Line("EXTRA_OBJS ?=");
    Line("OCG_RUNTIME_DIR ?= .");
    Line("OCG_RUNTIME_PATH := $(value OCG_RUNTIME_DIR)");
    Line("ifeq ($(strip $(OCG_RUNTIME_PATH)),)");
    Line("OCG_RUNTIME_PATH := ."); Line("endif");
    Line("OCG_RUNTIME_HEADER := $(OCG_RUNTIME_PATH)/ocg_runtime.h");
    Line("ocg_empty :="); Line("ocg_space := $(ocg_empty) $(ocg_empty)");
    Line("OCG_RUNTIME_DEP := $(subst $(ocg_space),\$(ocg_space),$(OCG_RUNTIME_HEADER))");
    Line("ocg_shell_quote = '$(subst ','\'',$(1))'");
    Line('OCG_RUNTIME_CPPFLAGS := -DOCG_RUNTIME_HEADER=$(call ocg_shell_quote,"$(OCG_RUNTIME_HEADER)")');
    (* Shell quoting preserves literal colons in the compiler path. *)
    Write("ORPC ?= "); Args.GetArg(0, exe); Quoted(exe); Ln;
    (* Keep the user's original short command argument and option suffix.
       Resolved ORPRED paths can exceed the command scanner's token limit. *)
    i := 0; arg[i] := '"'; INC(i); j := 0;
    WHILE rootArg[j] # 0X DO arg[i] := rootArg[j]; INC(i); INC(j) END;
    arg[i] := '"'; INC(i); arg[i] := "/"; INC(i); j := 0;
    WHILE flags[j] # 0X DO arg[i] := flags[j]; INC(i); INC(j) END; arg[i] := 0X;
    Write("ROOT_ARGUMENT := "); Quoted(arg); Ln;

    Write("MODULES :="); p := first;
    WHILE p # NIL DO Write(" "); Write(p.name); p := p.next END; Ln;
    Write("OBJECTS := $(addsuffix "); Write(objSuffix); Line(",$(MODULES))");
    IF stack THEN
      Write("OBJECTS += ocg_stack_runtime"); Line(objSuffix);
      Line("OCG_STACK_LIBS ?= $(if $(findstring linux,$(shell $(CC) -dumpmachine)),-pthread)");
      Write("ocg_stack_runtime"); Write(objSuffix); Line(": $(subst $(ocg_space),\$(ocg_space),$(OCG_RUNTIME_PATH))/host/stack.c $(OCG_RUNTIME_DEP)");
      Tab; Line("$(CC) $(CPPFLAGS) $(OCG_RUNTIME_CPPFLAGS) $(OCG_TARGET_FLAGS) -I$(call ocg_shell_quote,$(OCG_RUNTIME_PATH)) $(CFLAGS) $(OCG_SHARED_CFLAGS) -MMD -MP -c $(call ocg_shell_quote,$(OCG_RUNTIME_PATH)/host/stack.c) -o $@")
    END;
    IF shared THEN SharedVariables END;
    Write("TARGET := ");
    IF shared & ~program THEN Write("lib"); Write(root.name); Line("$(SHLIB_EXT)")
    ELSE Write(root.name); Line("$(EXEEXT)") END;
    Line("DEPS := $(OBJECTS:.o=.d) $(patsubst %.o,%.d,$(filter %.o,$(EXTRA_OBJS) $(STARTUP_OBJS)))");
    Write("SOURCES :="); p := first;
    WHILE p # NIL DO Write(" "); Path(p.path); p := p.next END; Ln; Ln;
    Line(".PHONY: all clean clobber"); Line("all: $(TARGET)"); Ln;
    IF shared THEN SharedRules(first, program)
    ELSE
      Write("$(TARGET): $(OBJECTS) $(EXTRA_OBJS) "); Write(name);
      IF Target.Cortex # 0 THEN Write(" $(LDSCRIPT) $(STARTUP_OBJS)") END; Ln;
      IF Target.Cortex # 0 THEN
        Tab; Line('@test -n "$(LDSCRIPT)" || { echo "Set LDSCRIPT to your MCU linker script and STARTUP_OBJS to startup/vector objects"; exit 1; }');
        Tab; Line("$(CC) $(OCG_TARGET_FLAGS) $(LDFLAGS) -T$(call ocg_shell_quote,$(LDSCRIPT)) -o $@ $(OBJECTS) $(STARTUP_OBJS) $(EXTRA_OBJS) $(LDLIBS)")
      ELSE
        Tab; Write("$(CC) $(OCG_TARGET_FLAGS) $(LDFLAGS) -o $@ $(OBJECTS) $(EXTRA_OBJS) $(LDLIBS)");
        IF stack THEN Write(" $(OCG_STACK_LIBS)") END; Ln
      END; Ln;
      Line("%.o: %.c");
      Tab; Line("$(CC) $(CPPFLAGS) $(OCG_RUNTIME_CPPFLAGS) $(OCG_TARGET_FLAGS) -I$(call ocg_shell_quote,$(OCG_RUNTIME_PATH)) $(CFLAGS) -MMD -MP -MF $(@:.o=.d) -MT $@ -c $< -o $@"); Ln;
      IF Target.Cortex # 0 THEN
        Line("%.o: %.S");
        Tab; Line("$(CC) $(CPPFLAGS) $(OCG_TARGET_FLAGS) $(ASFLAGS) -MMD -MP -MF $(@:.o=.d) -MT $@ -c $< -o $@"); Ln;
        Line("%.o: %.s");
        Tab; Line("$(CC) $(OCG_TARGET_FLAGS) $(ASFLAGS) -c $< -o $@"); Ln
      END;
    END;
    p := first;
    WHILE p # NIL DO
      q := first; WHILE q # NIL DO q.listed := FALSE; q := q.next END;
      Write(p.name); Write(objSuffix); Write(": "); Write(p.name); Write(".c $(OCG_RUNTIME_DEP)");
      IF shared THEN Write(" $(OCG_SHARED_HEADER)") END;
      DependencyHeaders(first, p); Ln; p := p.next
    END; Ln;
    Line("# A source edit retranslates the graph; identical C/H files keep their timestamps.");
    Write(name); Line(": $(SOURCES)");
    Tab; Line("$(ORPC) Compile $(ROOT_ARGUMENT)");
    (* Refresh after a body-only edit too, otherwise unchanged makefile bytes
       would leave this rule perpetually older than its Oberon sources. *)
    Tab; Line('touch "$@"'); Ln;
    Line("# Empty source rules let removal of an obsolete import regenerate the graph.");
    p := first;
    WHILE p # NIL DO Path(p.path); Line(":"); p := p.next END; Ln;
    Line("-include $(DEPS)"); Ln;
    Line("clean:"); Tab; Write("$(RM) $(OBJECTS) $(DEPS) $(TARGET)");
    IF shared THEN Write(" $(addprefix lib,$(addsuffix $(SHLIB_EXT),$(MODULES))) $(SUPPORT_LIB)") END; Ln;
    Ln; Line("clobber: clean");
    Tab; Line("$(RM) $(addsuffix .c,$(MODULES)) $(addsuffix .h,$(MODULES)) $(addsuffix .csmb,$(MODULES)) $(addsuffix .pos,$(MODULES))");
    OCGFiles.Publish(name, file)
  END
END END WriteMakefile;
END OCGMake.
