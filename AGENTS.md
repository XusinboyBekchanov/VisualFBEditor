# VisualFBEditor Project AI Collaboration Guide

> Objective: Help the next AI quickly understand the project, locate problems, make safe changes, and verify results.  
> Scope: Repository root `d:/Reasonix/Project/VisualFBEditor/`. Paths in this document are relative to this root directory by default.

---

## 1. Understand the Project in One Sentence

VisualFBEditor is a FreeBASIC IDE written in **FreeBASIC** and based on **MyFbFramework (MFF)**: it provides code editing, visual form/report design, project management, compilation, debugging, AI chat, Web IDE, and other features.

The most important mental model:

> **Source code is the single source of truth for the designer.**  
> Statements such as `Type ... Extends Form`, `With` inside `Constructor`, `.Name`, `.Text`, `.SetBounds`, `.Parent`, `.Designer`, and `.OnClick = Cast(Sub(ByRef Designer As My.Sys.Object, ByRef Sender As Control), @COntrolName_Click)` in `.frm` / `.bas` files are both program code and form design data. The designer simply displays these source objects; property editing is ultimately written back as text through `ChangeControl`.

---

## 2. Remember These Directories First

| Path | Purpose | Modification Priority |
|---|---|---|
| `src/` | IDE main source code, current mainline | **Primary modification area** |
| `Controls/MyFbFramework/mff/` | MFF control library source; the IDE statically includes it, and the DLL/SO is dynamically loaded by the designer | Modify when controls/properties/designer are involved |
| `Settings/` | IDE INI, language, themes, keywords, code snippets | Modify when configuration/UI text is involved |
| `Templates/` | New file/project templates | Modify when templates are involved |
| `Resources/` | Icons, cursors, images | Modify when resources are involved |
| `compiler/` | Bundled FreeBASIC compiler and toolchain | Generally do not modify; except for compiler-specific work |
| `Examples/`, `Projects/`, `Help/`, `AddIns/`, `Tools/` | Examples, user projects, documentation, plugins, external tools | As needed |
| `src0/`, `src1/`, `Temp/`, root-directory `src*.zip` | Historical snapshots, backups, experimental scripts | **Do not treat as current code to modify** |

`VisualFBEditor.vfp` explicitly lists the current source modules, and the main module is `*File=src/VisualFBEditor.bas`. When adding IDE source files, you must also register them in `VisualFBEditor.vfp` and in the include list of `src/VisualFBEditor.bas`.

Note: The naming/encoding conventions in `Controls/MyFbFramework/AGENTS.md` remain valid, but paths such as `d:/LeStoreDownload/...` belong to the old workspace. For the current repository, this document takes precedence.

---

## 3. Architecture Map

### 3.1 Startup and Module Relationships

```text
src/VisualFBEditor.bas
  ├─ platform macros, output name, window class prefix, global error fallback
  ├─ include Main.bi / Debug.bi / Designer.bi / TabWindow.bi / frm*.bi
  └─ create frmMain → pApp->Run → exit cleanup

src/Main.bi + src/Main.bas
  ├─ global state, main form assembly, menus/toolbars
  ├─ LoadSettings: read Settings/*.ini
  ├─ project management: open/save .vfp, .vfs
  ├─ compile/run/external tools
  └─ toolbox scanning: parse control library .bi/.bas → pComps/TypeElement

src/TabWindow.bi + src/TabWindow.bas
  ├─ tab state for each open file
  ├─ EditControl code model
  ├─ FormDesign: parse source → create designer controls
  ├─ ReadObjProperty / WriteObjProperty / PropertyChanged
  └─ ChangeControl: designer operation → write back source text

src/Designer.bi + src/Designer.bas
  ├─ design canvas, drag, selection, alignment, Hook
  ├─ SymbolsType function pointer table
  └─ DyLibLoad control library DLL/SO, parse CreateControl/ReadProperty/...

src/EditControl.bi + src/EditControl.bas
  └─ self-developed code editor: lines, selection, undo, folding, IntelliSense

src/Debug*.bas
  └─ GDB / MI / DAP / LLDB / Web / Edit-and-Continue and other debug backends

src/AIChatView.bas, src/WebIDE_lib.js
  └─ AI chat and Web IDE integration
```

Common FreeBASIC project patterns: `.bi` files contain type declarations, `Common Shared`, and `Declare`; `.bas` or `.frm` files contain implementations, and the end of a `.bi` usually includes the corresponding implementation, for example `Main.bi` includes `Main.bas` at the end. `src/makefile` uses `-d __USE_MAKE__` to disable this inline include and switch to separate object compilation. New files/projects must be based on the corresponding template files in the `Templates` directory.

### 3.2 Core Domain Concepts

| Concept | Meaning |
|---|---|
| `ProjectElement` | A `.vfp` project: file list, main file, compiler, version, Android SDK/NDK, and other configurations |
| `TabWindow` | An open document/tab, holding the code editor, designer, project nodes, property and event state |
| `EditControl` | Self-developed code editor control, managing code content, selection, undo, and syntax information |
| `Designer` | Visual designer, managing real control objects, selection, dragging, grid, and Hook |
| `DesignControl` | Control wrapper node in the designer |
| `SymbolsType` | The designer's "reflection interface" to control libraries, containing function pointers such as `CreateControl`, `ReadProperty`, `WriteProperty`, `DeleteComponent` |
| `TypeElement` | Class/property/event/procedure metadata parsed from source code, driving the toolbox, property grid, and IntelliSense |
| `.vfp` / `.vfs` / `.frm` | Project file / session file / form source code; `.frm` is essentially FreeBASIC source code |

### 3.3 Key Data Flows

```text
Disk .bas/.frm/.rpt/.bi
  → AddTab → TabWindow → EditControl.Content
  → FormDesign parses Type/Constructor/With
  → Designer dynamically calls MFF exported functions to create real controls

User drags / changes properties
  → Designer callbacks (OnModified / OnInsertControl / ...)
  → ReadObjProperty / WriteObjProperty (via SymbolsType)
  → ChangeControl
  → EditControl.InsertLine / ReplaceLine
  → TabWindow.Save → disk source code

Source code changes
  → FormDesign / FillAllProperties
  → property grid, event table, class/procedure drop-down refresh

Menu/toolbar
  → Sender.ToString string
  → Select Case in VisualFBEditor.bas
  → CompileAndRun / SaveProject / OpenProject / Designer commands
```

---

## 4. Build, Run, and Debug

### 4.1 Basic Requirements

- FreeBASIC ≥ 1.10.0; the repository includes `compiler/fbc32.exe` and `compiler/fbc64.exe`.
- The IDE is a portable program, but it **must be launched from the project root directory**; otherwise `ExePath` points to the wrong location, and the relative paths for `Settings/`, `Templates/`, language files, and `DebugInfo.log` will fail.
- `src/VisualFBEditor.bas:10` defines `__USE_GTK__` by default. To use the WinAPI branch, add `-d __USE_WINAPI__` on the command line.
- The output filename is determined by `#cmdline` at the top of the source; the command-line `-x` may be overridden. For test builds, do not rely solely on `-x` to rename.
- The current workspace has no `.git/` and no executable CI configuration; do not assume there are branches/pipelines.

### 4.2 Building the 64-bit IDE with Windows PowerShell

Run from the root directory:

```powershell
cd src
& "../compiler/fbc64.exe" "VisualFBEditor.bas" -s gui -exx -gen gcc `
  -Wc -O2 -Wc -Wno-maybe-uninitialized `
  -Wc -Wno-dangling-pointer -Wc -Wno-return-local-addr `
  -d __USE_WINAPI__ `
  -x "../VisualFBEditor64.exe" "VisualFBEditor.rc" `
  -i "../Controls/MyFbFramework" `
  -p "../Controls/MyFbFramework/lib/win-x64" -v
```

32-bit: replace `fbc64.exe` with `fbc32.exe`, replace `lib/win-x64` with `lib/win-x86`, and output `VisualFBEditor32.exe`.

For the default GTK2 build, do not add `-d __USE_WINAPI__`; the output name is usually `VisualFBEditor64_gtk2.exe`. For GTK3/GTK4, add `-d __USE_GTK3__` / `-d __USE_GTK4__`.

### 4.3 Rebuilding the MFF Designer DLL

After modifying controls under `Controls/MyFbFramework/mff/`, you must rebuild the corresponding DLL/SO; otherwise the IDE designer will still load the old library.

```powershell
cd Controls/MyFbFramework/mff
& "../../../compiler/fbc64.exe" -b "mff.bi" -exx -v -dll "mff.rc" `
  -i "../.." -p "../../lib/win-x64"
```

The output is determined by the `#cmdline` in `mff/mff.bi`, usually `../mff64.dll`; 32-bit output goes to `../mff32.dll`.

### 4.4 Existing Scripts and Documentation

- `Compile32.bat` / `Compile64.bat`: root-directory build scripts.
- `Compile.sh`, `DownloadAndCompile*.sh`: Linux/download build scripts.
- `Build-Configuration.md`: standard build configuration, but many absolute paths in the document are from old machines; adjust them for your machine.
- `README.md` / `README_CN.md`: platform build examples and known issues.

### 4.5 Debugging and Logging

- GDB configuration is in `Settings/VisualFBEditor32.ini` and `Settings/VisualFBEditor64.ini`.
- The current workspace may not contain `gdb.exe`; it may be in the toolchain directory—confirm first.
- For runtime diagnostics, use `Debug.Print`; logs are written to `DebugInfo.log` in the same directory as the exe. `Print` can also be used.
- For high-resolution timing, use `TimerHiRes` from `SysUtils.bi`; do not use `Timer`, whose resolution is about 15.6 ms.

### 4.6 Current Testing Status

- The IDE itself has no unified `make test`.
- The `compiler/` subtree has `fbcunit` and makefile targets `unit-tests` / `log-tests` / `warning-tests`.
- After changes, at minimum manually verify the scenarios listed in Section 8.

---

## 5. Coding Conventions and Hard Pitfalls

### 5.1 FreeBASIC Naming

- Variable/parameter names must not be the same as FreeBASIC keywords or built-in functions, because FB symbols are case-insensitive. High-risk names: `Left`, `Right`, `Mid`, `Str`, `Len`, `Val`, `Abs`, `Int`, `Date`, `Time`, `Hex`, `Oct`, `Trim`, `UCase`, `LCase`, etc. Generally no fewer than 4 characters.
- Parameter names must also not be the same as member names of the containing type or parameter type names; for example, avoid `Canvas As Canvas`.
- Identifiers are generally no fewer than 4 characters; loop indices `i/j/x/y` may be exceptions.
- In MFF control methods, do not use `Left(s, n)`; it will collide with the `Control.Left` property; use `Mid(s, 1, n)` or `..Left(s, n)`.

### 5.2 Strings and Encoding

- New code should uniformly use `WString`; fields use `WString Ptr` + `WLet` / `WDeAllocate`. Historical repository code uses `UString` extensively; do not mechanically replace globally.
- Use **UTF-8 with BOM** when writing/saving source code, configuration, and language files.
- Chinese batch scripts are mostly GBK/ANSI; keep the original encoding when editing; in CMD, run `chcp 936` first.
- UI text should uniformly go through `ML()`; language files are in `Settings/Languages/*.lng`; new text must be synchronized across language files.

### 5.3 Global State and Threads

- `src/Main.bi` has many `Common Shared` declarations: main form, property grid, toolbar, compile/debug state, paths, tool lists, etc.
- Compilation, find/replace, AI requests, etc. commonly use `ThreadCreate_` for background execution; UI updates must be wrapped with `ThreadsEnter` / `ThreadsLeave`.
- Do not directly manipulate UI controls or global lists in a worker thread.
- When adding a global collection, synchronize initialization, loading, saving, and exit cleanup logic.

### 5.4 Designer and DLL Contracts

- The designer looks up exported functions by string; function names, property-name casing, and dotted paths (such as `Location.X`) are cross-DLL contracts.
- The ABI/object layout of MFF inside the IDE and `mff32.dll` / `mff64.dll` must match, otherwise it may crash.
- `src/VisualFBEditor.bas` uses `__MFF_WINDOW_CLASS_PREFIX__ "VFBE."` to prevent the IDE and old DLLs from fighting over window procedures; do not delete it arbitrarily.
- Linux uses `--no-export-dynamic` to prevent old designer libraries from mistakenly calling symbols inside the IDE.
- `Hook` / `UnHook` and `HookParent` / `UnHookParent` must be paired; after `Designer` is rebuilt, callbacks must be rebound.

### 5.5 Source Code Round-Trip

- The `.frm` constructor code is design data. When adding code-generation formats, you must also make `TabWindow.FormDesign` able to re-parse them; otherwise save/open round-trips will corrupt the design.
- The `ML("...")` property has special round-trip rules: the property page displays clean text, `ML("...")` is a code-generation behavior, and markers can be stored in - DPI-related code must distinguish design units from physical pixels; do not mix them; 
- Common null pointers: `TabWindow Ptr`, `Designer Ptr`, `DesignControl`, `SymbolsType Ptr`, `ReadPropertyFunc` / `WritePropertyFunc`, `pComps`, `pControlLibraries`, `plvProperties->SelectedItem`. Follow the defensive checks like `If xxx = 0 Then Exit` in the source.

---

## 6. Standard Bug-Fixing Process

1. **Confirm the code source**: modify only `src/` and necessary `Controls/MyFbFramework/mff/`; do not fix in `Temp/` or zip snapshots.
2. **Locate the module**:
   - Startup/command dispatch → `src/VisualFBEditor.bas`
   - Main form/menu/compilation/project/settings → `src/Main.bas` + `src/Main.bi`
   - Tabs/properties/code generation/source round-trip → `src/TabWindow.bas` + `src/TabWindow.bi`
   - Designer interaction → `src/Designer.bas` + `src/Designer.bi`
   - Code editor → `src/EditControl.bas` + `src/EditControl.bi`
   - Debugging → `src/Debug*.bas`
   - Control properties/creation → `Controls/MyFbFramework/mff/<Control>.bi/.bas`
3. **Check historical records**: root-directory `修改日志_*.md`, `changes_cn.txt`, and `compiler/CHANGELOG_*.md` have recorded many similar pitfalls.
4. **Make minimal changes**: synchronize `.bi` declarations with `.bas`/`.frm` implementations; when adding IDE files, synchronize `VisualFBEditor.vfp` and the include list.
5. **Rebuild**: if the IDE is changed, rebuild the IDE; if MFF is changed, also rebuild the MFF DLL/SO for the corresponding bitness/backend.
6. **Verify by launching from the root directory**: do not launch from `Temp/` or other subdirectories.
7. **Regression verification**: at minimum cover the scenarios in Section 8 relevant to the change.

---

## 7. Common Locations for New Features

| Requirement | Main Modification Points |
|---|---|
| Add menu/command | `src/Main.bas` creates menu/toolbar items; add a branch in `Select Case Sender.ToString` in `src/VisualFBEditor.bas`; add `ML()` keys in `Settings/Languages/*.lng`; modify `Settings/HotKeys.txt` if shortcuts are needed |
| Add dialog | `src/frmXxx.bi` + `src/frmXxx.frm`; register in the include list of `src/VisualFBEditor.bas` and in `VisualFBEditor.vfp` |
| Add control | `Controls/MyFbFramework/mff/<Control>.bi/.bas`; branches in `mff/mff.bi` `CreateControl` / `CreateComponent`; rebuild DLL; add icons/toolbox resources if needed |
| Add property | fields and `ReadProperty` / `WriteProperty` in the control `.bi/.bas`; parsing in `LoadFunctions` in `src/Main.bas`; `FillProperties`, `GetPropertyType`, `ReadObjProperty`, `WriteObjProperty`, `ChangeControl` in `src/TabWindow.bas`; help/language files |
| Add designer behavior | `SymbolsType` / callback fields in `src/Designer.bi`; implementation in `src/Designer.bas`; bind callbacks near `src/TabWindow.bas:10245`; when cross-DLL, the MFF side must also export same-named functions |
| Change code-generation rules | `ChangeControl`, event generation logic in `src/TabWindow.bas`; synchronously modify the `FormDesign` parser; verify both `With Ctrl` and ordinary `.Prop =` styles |
| Add file format | file filters, icon determination, `OpenFiles` / `Save*`, `MRU` in `src/Main.bas`; parsing/serialization logic; `Templates/` |
| Add setting item | global variables in `src/Main.bi`; `LoadSettings` / save logic in `src/Main.bas`; `Settings/VisualFBEditor*.ini` for four platforms; options dialog |
| Add debug backend | `src/Debug*.bas`, and register in debug configuration/menu |
| Add AI capability | `src/AIChatView.bas`, AI configuration in `src/Main.bas`; `reasonix.toml` is the current AI Agent configuration, not business settings; modify cautiously |

---

## 8. Recommended Post-Change Verification Checklist

Select according to the scope of changes:

1. **Build**: the 64-bit IDE compiles; after changing MFF, the corresponding `mff32.dll` / `mff64.dll` / `.so` has been rebuilt.
2. **Startup**: launch from the project root; `Settings/`, language files, and `Templates/` load normally.
3. **Toolbox**: the target control appears; when the control library path is wrong, there is a clear prompt and no silent failure.
4. **Designer round-trip**: create a new form → drag controls → save → reopen → control count, positions, properties, and events are consistent.
5. **Two-way property synchronization**: after changing the property page, source code updates correctly; after changing source properties, the designer/property page recognizes them correctly.
6. **Code generation**: verify both static/non-static event handlers; `ML("...")` wrapping is not lost.
7. **File formats**: `.vfp` projects, `.vfs` sessions, `.frm` / `.rpt` open and save normally.
8. **Multilingual and encoding**: Chinese language files, UTF-8/UTF-16 `.lng`, and source BOM read/write normally.
9. **Threads**: find/replace, compile/stop, debug start/interrupt/end; UI updates do not directly operate across threads.
10. **DPI**: 150%/200% scaling, dual-screen movement, dialog centering, toolbar images, design panel layout.
11. **Empty paths**: no active tab, no selected project, executing commands immediately after closing the designer—none should crash.

---

## 9. Hard Prohibitions for AI

- Do not treat `src0/`, `src1/`, `Temp/`, or root-directory zip files as sources of current code.
- Do not modify only `.bas` and forget `.bi`, and do not modify only MFF source and forget to rebuild the DLL.
- Do not add parameters/variables with the same names as FB built-in functions.
- Do not directly change generated-code formats without changing the parser.
- Do not directly operate UI in background threads.
- Do not assume `ReadPropertyFunc` / `WritePropertyFunc` always exist.
- Do not write physical pixels into design-unit fields.
- Do not launch the IDE from outside the project root for verification.
- Do not rely on `DebugInfo.log` to fully display Chinese diagnostic information.