# VisualFBEditor Standard Compilation Configuration

> Last updated: 2025-06-27
> Applies to: **VisualFBEditor** IDE + **MyFbFramework** control library

Project overview in one sentence: VisualFBEditor is a FreeBASIC IDE written in **FreeBASIC** and based on **MyFbFramework (MFF)**: it provides code editing, visual form/report design, project management, compilation, debugging, AI chat, Web IDE, and other features.

---

## 1. Project Structure


```
Project root directory `../VisualFBEditor/`
├── compiler/                          # FreeBASIC compiler
│   ├── fbc32.exe                      # 32-bit compiler
│   ├── fbc64.exe                      # 64-bit compiler
│   ├── bin/win32/                     # 32-bit GCC toolchain
│   ├── bin/win64/                     # 64-bit GCC toolchain
│   ├── inc/                           # Standard header files
│   └── lib/                           # Standard library files
├── Controls/MyFbFramework/            # This framework (MFF)
│   ├── mff/                           # Source directory
│   │   ├── mff.bi                     # Main header file (contains #cmdline output path)
│   │   ├── mff.rc                     # Resource file
│   │   ├── Form.bi / Form.bas        # Form module
│   │   ├── Control.bi / Control.bas  # Control base class
│   │   └── ...                        # Other control modules
│   ├── lib/win-x64/                   # 64-bit third-party libraries
│   ├── lib/win-x86/                   # 32-bit third-party libraries
│   ├── mff64.dll                      # Compiled 64-bit DLL
│   ├── mff32.dll                      # Compiled 32-bit DLL
│   └── inc/                           # Additional header files
└── src/                               # IDE source code
    └── VisualFBEditor.bas             # IDE main entry
```

## 2. Compiler Paths

| Target architecture | Compiler path |
|---------|-----------|
| **32-bit (x86)** | `../VisualFBEditor/compiler/fbc32.exe` |
| **64-bit (x64)** | `../VisualFBEditor/compiler/fbc64.exe` |

## 3. Compilation Commands

### 3.12 Compiling VisualFBEditor IDE

#### 64-bit IDE

```
"../compiler/fbc64.exe" ^
    "VisualFBEditor.bas" ^
    -s gui ^
    -exx ^
    -gen gcc ^
    -Wc -O2 -Wc -Wno-maybe-uninitialized -Wc -Wno-dangling-pointer -Wc -Wno-return-local-addr ^
    -x "../VisualFBEditor64.exe" ^
    "VisualFBEditor.rc" ^
    -i "../Controls/MyFbFramework" ^
    -p "../Controls/MyFbFramework/lib/win-x64" ^
    -v
```

#### 32-bit IDE

```
"../compiler/fbc32.exe" ^
    "VisualFBEditor.bas" ^
    -s gui ^
    -exx ^
    -gen gcc ^
    -Wc -O2 -Wc -Wno-maybe-uninitialized -Wc -Wno-dangling-pointer -Wc -Wno-return-local-addr ^
    -x "../VisualFBEditor32.exe" ^
    "VisualFBEditor.rc" ^
    -i "../Controls/MyFbFramework" ^
    -p "../Controls/MyFbFramework/lib/win-x86" ^
    -v
```

## 4. Compilation Parameter Description

| Parameter | Description |
|------|------|
| `-b "VisualFBEditor.bas"` | Specifies the compilation entry file (main module) |
| `-s gui` | Generates a GUI subsystem program (IDE only) |
| `-exx` | Enables exception handling and null pointer checks |
| `-v` | Verbose output (shows the compilation process) |
| `-gen gcc` | Uses the GCC backend to generate code (IDE only) |
| `-Wc -O2 -Wc -Wno-maybe-uninitialized -Wc -Wno-dangling-pointer -Wc -Wno-return-local-addr` | Optimization flags passed to GCC: O2-level optimization (IDE only) |
| `-x <file>` | Specifies the output file path |
| `-i <path>` | Adds a header file search path |
| `-p <path>` | Adds a library file search path |
| `<file>.rc` | Resource file (icons, version information, etc.) |

## 5. Path Reference Notes

### Include Paths (-i)

| Path | Purpose |
|------|------|
| `Controls/MyFbFramework` | MFF framework root directory (for referencing header files when compiling the IDE); MFF framework source code can also be viewed here |

### Library Paths (-p)

| Architecture | Path | Contents |
|------|------|------|
| **x64** | `Controls/MyFbFramework/lib/win-x64` | 64-bit third-party libraries (cairo, curl, sqlite3, WebView2, etc.) |
| **x86** | `Controls/MyFbFramework/lib/win-x86` | 32-bit third-party libraries (same as above) |

## 6. Quick Compilation Script (Recommended Configuration)

### Compile.bat (located in the project root directory)

```batch
@echo on
set FBC32=%~dp0compiler/fbc32.exe
set FBC64=%~dp0compiler/fbc64.exe
set MFF_ROOT=%~dp0Controls/MyFbFramework

cd src

:: Compile 32-bit IDE
"%FBC32%" "VisualFBEditor.bas" -s gui -exx -gen gcc -Wc -O2 -Wc -Wno-maybe-uninitialized -Wc -Wno-dangling-pointer -Wc -Wno-return-local-addr -x "../VisualFBEditor32.exe" "VisualFBEditor.rc" -i "%MFF_ROOT%" -p "%MFF_ROOT%/lib/win-x86" -v

:: Compile 64-bit IDE
"%FBC64%" "VisualFBEditor.bas" -s gui -exx -gen gcc -Wc -O2 -Wc -Wno-maybe-uninitialized -Wc -Wno-dangling-pointer -Wc -Wno-return-local-addr -x "../VisualFBEditor64.exe" "VisualFBEditor.rc" -i "%MFF_ROOT%" -p "%MFF_ROOT%/lib/win-x64" -v

pause
```

## 7. Compilation Output Artifacts

| File | Description | Architecture |
|------|------|------|
| `VisualFBEditor32.exe` | IDE 32-bit executable file | x86 |
| `VisualFBEditor64.exe` | IDE 64-bit executable file | x64 |

## 8. Debugger (GDB) Configuration

| Target architecture | GDB path |
|---------|----------|
| **32-bit (x86)** | `compiler/bin/win32/gdb.exe` |
| **64-bit (x64)** | `compiler/bin/win64/gdb.exe`|

INI configuration (`Settings/VisualFBEditor32.ini` / `Settings/VisualFBEditor64.ini`):
```ini
[Debuggers]
Version_0=gdb32
Path_0=./compiler/bin/win32/gdb.exe
Version_1=gdb64
Path_1=./compiler/bin/win64/gdb.exe
...
GDBDebugger32=gdb32
GDBDebugger64=gdb64
```

## 9. Notes

1. **Working directory**: IDE compilation must be executed in the `./src` directory. Start from the project root; `Settings/`, language files, and `Templates/` load normally.
2. **Output path**: Located in the project root directory
3. **Resource file**: `VisualFBEditor.rc` is passed as a source file argument, not as a parameter to `-x`
4. **Dependency libraries**: The third-party library paths for 64-bit and 32-bit are different; please distinguish between `win-x64` and `win-x86`
5. **Exception handling**: `-exx` enables runtime error checking; recommended to keep during debugging