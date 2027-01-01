@echo off
@rem Builds the IDE (src/VisualFBEditor.bas) as libmff-app.so of this Android project.
@rem Then gradlew assembleDebug makes the APK: app/build/outputs/apk/debug/app-debug.apk
@rem build-native.bat [arm64-v8a|x86_64|x86]: only that library, without it all of them
setlocal
if "%FBC%" == "" set FBC=D:\GitHub\fbc\fbc.exe
if "%NDK%" == "" set NDK=D:\GitHub\android-ndk-r12b-windows-x86\android-ndk-r12b
set APP=%~dp0app\src\main\jniLibs
@rem The shared objects of the IDE are constructed before its main code: see fbinitorder.h
set INITORDER=-Wc -include,"%~dp0fbinitorder.h"
cd /d "%~dp0..\src"
if "%1" == "" (
	call :build arm64-v8a && call :build x86_64 && call :build x86
) else (
	call :build %1
)
exit /b %errorlevel%

@rem The gcc of the NDK for the ABI, the libraries of the sysroot (x86_64 has the 32-bit ones in usr/lib)
:build
set SYSLIB=usr/lib
if "%1" == "arm64-v8a" set TRIPLE=aarch64-linux-android& set ARCH=arm64& set TOOLS=aarch64-linux-android-4.9
if "%1" == "x86_64" set TRIPLE=x86_64-linux-android& set ARCH=x86_64& set TOOLS=x86_64-4.9& set SYSLIB=usr/lib64
if "%1" == "x86" set TRIPLE=i686-linux-android& set ARCH=x86& set TOOLS=x86-4.9
set PREFIX=%NDK%\toolchains\%TOOLS%\prebuilt\windows\bin\%TRIPLE%-
set GCC=%PREFIX%gcc.exe
set AS=%PREFIX%as.exe
set LD=%PREFIX%ld.exe
set SYSROOT=%NDK%/platforms/android-21/arch-%ARCH%
if not exist "%APP%\%1" mkdir "%APP%\%1"
"%FBC%" VisualFBEditor.bas -x "%APP%/%1/libmff-app.so" -target %TRIPLE% -gen gcc -i ../Controls/MyFbFramework -v -dll %INITORDER% -sysroot "%SYSROOT%" -p "%SYSROOT%/%SYSLIB%" -Wl "-L %SYSROOT%/%SYSLIB%"
exit /b %errorlevel%
