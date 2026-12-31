@echo off
rem Downloads VisualFBEditor and MyFbFramework and compiles them with your FreeBASIC:
rem   DownloadAndCompile.bat [folder of FreeBASIC with fbc32.exe and fbc64.exe]
rem Without the folder: the variables FBC32 and FBC64, then PATH, then the folder is asked.
if not "%~1" == "" set "FBC32=%~f1\fbc32.exe"
if not "%~1" == "" set "FBC64=%~f1\fbc64.exe"
if not defined FBC32 for %%i in (fbc32.exe) do set "FBC32=%%~$PATH:i"
if not defined FBC64 for %%i in (fbc64.exe) do set "FBC64=%%~$PATH:i"
if defined FBC32 if defined FBC64 goto check
set "FBCDIR="
set /p "FBCDIR=Enter the folder of FreeBASIC (with fbc32.exe and fbc64.exe): "
if not defined FBCDIR exit /b 1
set "FBC32=%FBCDIR%\fbc32.exe"
set "FBC64=%FBCDIR%\fbc64.exe"
:check
if not exist "%FBC32%" echo Not found: "%FBC32%"& exit /b 1
if not exist "%FBC64%" echo Not found: "%FBC64%"& exit /b 1
@echo on

curl -L -O https://github.com/XusinboyBekchanov/VisualFBEditor/archive/master.zip

PowerShell Expand-Archive -LiteralPath "master.zip" -DestinationPath "." -Force

Rename VisualFBEditor-master VisualFBEditor

curl -L -O https://github.com/XusinboyBekchanov/MyFbFramework/archive/master.zip

PowerShell Expand-Archive -LiteralPath "master.zip" -DestinationPath "VisualFBEditor\Controls" -Force

cd VisualFBEditor\Controls

Rename MyFbFramework-master MyFbFramework

cd MyFbFramework\mff

"%FBC32%" -b "mff.bi" "mff.rc" -dll -x "../mff32.dll" -v
"%FBC64%" -b "mff.bi" "mff.rc" -dll -gen gcc -Wc -O3 -x "../mff64.dll" -v

cd ..\..\..\..\VisualFBEditor\src

"%FBC32%" "VisualFBEditor.bas" -s gui -x "../VisualFBEditor32.exe" "VisualFBEditor.rc" -i "..\Controls\MyFbFramework" -v
"%FBC64%" "VisualFBEditor.bas" -s gui -gen gcc -Wc -O3 -x "../VisualFBEditor64.exe" "VisualFBEditor.rc" -i "..\Controls\MyFbFramework" -v

cd ..\..\
