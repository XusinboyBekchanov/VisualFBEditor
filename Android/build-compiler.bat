@echo off
@rem Builds the compiler of the IDE on the device: libfbc.so (fbc, writes C code) and libfbrun.so (Compiler/fbrun.c:
@rem TinyCC and the runtime of FreeBASIC, compiles the C code in memory and runs it). They are executables: an app can
@rem start only the files of the folder of its native libraries, and only lib*.so of the APK are copied to it.
@rem libfbform.so is fbrun.c as a library, for the programs with forms (ProgramActivity.java)
@rem build-compiler.bat [arm64-v8a|x86_64|x86]: only that ABI, without it all of them
setlocal
if "%FBCROOT%" == "" set FBCROOT=D:\GitHub\fbc
if "%FBC%" == "" set FBC=%FBCROOT%\fbc.exe
if "%NDK%" == "" set NDK=D:\GitHub\android-ndk-r12b-windows-x86\android-ndk-r12b
set APP=%~dp0app\src\main\jniLibs
set SRC=%~dp0Compiler
if "%1" == "" (
	call :build arm64-v8a && call :build x86_64 && call :build x86
) else (
	call :build %1
)
exit /b %errorlevel%

:build
set SYSLIB=usr/lib
@rem fbc gives the 32-bit one on all ABIs
set LINKER=/system/bin/linker64
if "%1" == "arm64-v8a" set TRIPLE=aarch64-linux-android& set ARCH=arm64& set TOOLS=aarch64-linux-android-4.9& set FBARCH=aarch64& set CPU=ARM64& set RT=lib-arm64.c
if "%1" == "x86_64" set TRIPLE=x86_64-linux-android& set ARCH=x86_64& set TOOLS=x86_64-4.9& set SYSLIB=usr/lib64& set FBARCH=x86_64& set CPU=X86_64& set RT=libtcc1.c va_list.c alloca.S
if "%1" == "x86" set TRIPLE=i686-linux-android& set ARCH=x86& set TOOLS=x86-4.9& set FBARCH=x86& set CPU=I386& set LINKER=/system/bin/linker& set RT=libtcc1.c alloca.S
set PREFIX=%NDK%\toolchains\%TOOLS%\prebuilt\windows\bin\%TRIPLE%-
set GCC=%PREFIX%gcc.exe
set AS=%PREFIX%as.exe
set LD=%PREFIX%ld.exe
set SYSROOT=%NDK%/platforms/android-21/arch-%ARCH%
if not exist "%APP%\%1" mkdir "%APP%\%1"

@rem The sources of fbc are compiled in a copy: the compiler writes its .c and .o files next to them
set WORK=%TEMP%\vfbe-fbc-%1
if exist "%WORK%" rmdir /s /q "%WORK%"
mkdir "%WORK%"
copy /y "%FBCROOT%\src\compiler\*.b*" "%WORK%" >nul
cd /d "%WORK%"
set FILES=
for %%f in (*.bas) do call set FILES=%%FILES%% %%f
"%FBC%" %FILES% -m fbc -x "%APP%/%1/libfbc.so" -target %TRIPLE% -gen gcc -O 1 -d ENABLE_STANDALONE -Wc -Wno-maybe-uninitialized -sysroot "%SYSROOT%" -p "%SYSROOT%/%SYSLIB%" -Wl "-s -dynamic-linker %LINKER% -L %SYSROOT%/%SYSLIB%" || exit /b 1
cd /d "%SRC%"
rmdir /s /q "%WORK%"

set RTFILES=
for %%f in (%RT%) do call set RTFILES=%%RTFILES%% tinycc/lib/%%f
set FBLIB=%FBCROOT%\lib\android-%FBARCH%
"%GCC%" --sysroot="%SYSROOT%" -O2 -s -fPIE -pie -fno-strict-aliasing -DONE_SOURCE=1 -DTCC_TARGET_%CPU% -Itinycc -include limits.h fbrun.c %RTFILES% "%FBLIB%\fbrt0pic.o" -Wl,--export-dynamic -Wl,--whole-archive "%FBLIB%\libfbmtpic.a" -Wl,--no-whole-archive -lm -ldl -llog -o "%APP%/%1/libfbrun.so" || exit /b 1
"%GCC%" --sysroot="%SYSROOT%" -O2 -s -fPIC -shared -Wl,-Bsymbolic -DFORM_LIBRARY -fno-strict-aliasing -DONE_SOURCE=1 -DTCC_TARGET_%CPU% -Itinycc -include limits.h fbrun.c %RTFILES% "%FBLIB%\fbrt0pic.o" -Wl,--whole-archive "%FBLIB%\libfbmtpic.a" -Wl,--no-whole-archive -lm -ldl -llog -o "%APP%/%1/libfbform.so"
exit /b %errorlevel%
