@echo off
@rem Builds the IDE (src/VisualFBEditor.bas) as libmff-app.so of this Android project.
@rem Then gradlew assembleDebug makes the APK: app/build/outputs/apk/debug/app-debug.apk
@rem build-native.bat [arm64-v8a|armeabi-v7a|x86_64|x86]: only that library, without it all of them but x86
@rem arm64-v8a and x86_64 are built with -gen gas64, armeabi-v7a with -gen gasarm (fbc with ir-gasarm64.bas and
@rem ir-gasarm.bas): no C compiler. x86 (old Intel devices, not in the APK) needs the gcc of the NDK: -gen gas has no PIC
setlocal
if "%FBC%" == "" set FBC=D:\GitHub\fbc\fbc.exe
if "%NDK%" == "" set NDK=D:\GitHub\android-ndk-r12b-windows-x86\android-ndk-r12b
set APP=%~dp0app\src\main\jniLibs
@rem The shared objects of the IDE are constructed before its main code: see fbinitorder.h
set INITORDER=-Wc -include,"%~dp0fbinitorder.h"
cd /d "%~dp0..\src"
if "%1" == "" (
	call :build arm64-v8a && call :build armeabi-v7a && call :build x86_64
) else (
	call :build %1
)
exit /b %errorlevel%

@rem The gcc of the NDK for the ABI, the libraries of the sysroot (x86_64 has the 32-bit ones in usr/lib)
:build
set SYSLIB=usr/lib
set GEN=gas64
if "%1" == "arm64-v8a" set TRIPLE=aarch64-linux-android& set ARCH=arm64& set TOOLS=aarch64-linux-android-4.9
if "%1" == "armeabi-v7a" set TRIPLE=arm-linux-androideabi& set ARCH=arm& set TOOLS=arm-linux-androideabi-4.9& set GEN=gasarm
if "%1" == "x86_64" set TRIPLE=x86_64-linux-android& set ARCH=x86_64& set TOOLS=x86_64-4.9& set SYSLIB=usr/lib64
if "%1" == "x86" set TRIPLE=i686-linux-android& set ARCH=x86& set TOOLS=x86-4.9
set PREFIX=%NDK%\toolchains\%TOOLS%\prebuilt\windows\bin\%TRIPLE%-
set GCC=%PREFIX%gcc.exe
set AS=%PREFIX%as.exe
set LD=%PREFIX%ld.exe
set SYSROOT=%NDK%/platforms/android-21/arch-%ARCH%
if not exist "%APP%\%1" mkdir "%APP%\%1"
if not "%1" == "x86" goto gas
"%FBC%" VisualFBEditor.bas -x "%APP%/%1/libmff-app.so" -target %TRIPLE% -gen gcc -i ../Controls/MyFbFramework -v -dll %INITORDER% -sysroot "%SYSROOT%" -p "%SYSROOT%/%SYSLIB%" -Wl "-L %SYSROOT%/%SYSLIB%"
exit /b %errorlevel%

@rem Without C code there is no fbinitorder.h: the same order (the runtime, the shared objects, the main code) is
@rem written into .init_array of the assembler code
:gas
"%FBC%" VisualFBEditor.bas -r -target %TRIPLE% -gen %GEN% -i ../Controls/MyFbFramework -v -dll
if errorlevel 1 exit /b 1
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0initorder.ps1" VisualFBEditor.asm
if errorlevel 1 exit /b 1
if "%GEN%" == "gasarm" set AS="%AS%" -meabi=5
if "%GEN%" == "gas64" set AS="%AS%"
%AS% --strip-local-absolute VisualFBEditor.asm -o VisualFBEditor.o
if errorlevel 1 exit /b 1
"%FBC%" VisualFBEditor.o -x "%APP%/%1/libmff-app.so" -target %TRIPLE% -gen %GEN% -mt -pic -v -dll -sysroot "%SYSROOT%" -p "%SYSROOT%/%SYSLIB%" -Wl "-L %SYSROOT%/%SYSLIB%"
set RESULT=%errorlevel%
del VisualFBEditor.asm VisualFBEditor.o
exit /b %RESULT%
