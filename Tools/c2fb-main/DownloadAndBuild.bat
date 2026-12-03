@echo off
setlocal EnableExtensions EnableDelayedExpansion
title VisualFBEditor - GitHub source builder (c2fb)

set "TOOL_DIR=%~dp0"
set "IDE_DIR=%TOOL_DIR%..\..\"
set "REPO_URL=https://github.com/fbxl-sj0/c2fb"
if defined C2FB_REPO_URL set "REPO_URL=%C2FB_REPO_URL%"
rem The version of c2fb is pinned (a commit); -ref takes another tag, commit or branch
set "BRANCH=aa3274ecd3c2019f414527df18deac230895a9e3"
if defined C2FB_BRANCH set "BRANCH=%C2FB_BRANCH%"
set "FBC_EXE="
if defined FBC set "FBC_EXE=%FBC%"
set "BITS=auto"
set "BUILD_ALL=0"
set "KEEP_SOURCE=0"
set "COMPAT=1"

:parse_args
if "%~1"=="" goto parse_done
if /I "%~1"=="-compiler" goto arg_compiler
if /I "%~1"=="-url" goto arg_url
if /I "%~1"=="-branch" goto arg_branch
if /I "%~1"=="-ref" goto arg_branch
if /I "%~1"=="-64" (set "BITS=64" & shift & goto parse_args)
if /I "%~1"=="-32" (set "BITS=32" & shift & goto parse_args)
if /I "%~1"=="-all" (set "BUILD_ALL=1" & shift & goto parse_args)
if /I "%~1"=="-keep" (set "KEEP_SOURCE=1" & shift & goto parse_args)
if /I "%~1"=="-no-compat" (set "COMPAT=0" & shift & goto parse_args)
if /I "%~1"=="-h" goto usage
echo Unknown option: %~1
goto fail

:arg_compiler
shift
if "%~1"=="" goto fail
set "FBC_EXE=%~1"
shift
goto parse_args

:arg_url
shift
if "%~1"=="" goto fail
set "REPO_URL=%~1"
shift
goto parse_args

:arg_branch
shift
if "%~1"=="" goto fail
set "BRANCH=%~1"
shift
goto parse_args

:parse_done
set "REPO_BASE=%REPO_URL%"
if "%REPO_BASE:~-4%"==".git" set "REPO_BASE=%REPO_BASE:~0,-4%"
set "ARCHIVE_URL=%REPO_BASE%/archive/%BRANCH%.zip"
for %%I in ("%REPO_BASE%") do set "REPO_NAME=%%~nxI"
set "BRANCH_DIR=%BRANCH:/=-%"
set "WORK_DIR=%TOOL_DIR%workspace"
set "SOURCE_DIR=%WORK_DIR%\c2fb"
set "EXTRACTED_DIR=%WORK_DIR%\%REPO_NAME%-%BRANCH_DIR%"
set "ARCHIVE_FILE=%WORK_DIR%\c2fb-source.zip"

echo Repository: %ARCHIVE_URL%
if defined FBC_EXE echo Compiler:   !FBC_EXE!

if defined FBC_EXE if exist "!FBC_EXE!" goto have_fbc
if defined FBC_EXE echo Warning: compiler not found: !FBC_EXE!
set "FBC_EXE="

if "%BITS%"=="32" goto find_fbc_32

:find_fbc_64
for /d %%D in ("%IDE_DIR%Compilers\FreeBASIC-*") do call :try_fbc "%%~D\fbc64.exe"
call :try_fbc "%IDE_DIR%compiler\fbc64.exe"
call :try_fbc fbc64.exe
call :try_fbc fbc.exe
call :try_fbc fbc32.exe
goto fbc_found

:find_fbc_32
for /d %%D in ("%IDE_DIR%Compilers\FreeBASIC-*") do call :try_fbc "%%~D\fbc32.exe"
call :try_fbc "%IDE_DIR%compiler\fbc32.exe"
call :try_fbc fbc32.exe
call :try_fbc fbc.exe
call :try_fbc fbc64.exe

:fbc_found
if not defined FBC_EXE (
	echo Error: FreeBASIC compiler not found. Pass -compiler "path\to\fbc.exe" or set FBC.
	goto fail
)

:have_fbc
echo Compiler:   !FBC_EXE!

if "%KEEP_SOURCE%"=="1" if exist "!SOURCE_DIR!\c2fb.bas" goto have_source

if not exist "!WORK_DIR!" mkdir "!WORK_DIR!"
if exist "!SOURCE_DIR!" rmdir /S /Q "!SOURCE_DIR!"
if exist "!EXTRACTED_DIR!" rmdir /S /Q "!EXTRACTED_DIR!"

echo Downloading !ARCHIVE_URL!
where curl >nul 2>nul
if not errorlevel 1 curl -L --fail --retry 3 -o "!ARCHIVE_FILE!" "!ARCHIVE_URL!"
if errorlevel 1 powershell -NoProfile -Command "(New-Object System.Net.WebClient).DownloadFile('!ARCHIVE_URL!','!ARCHIVE_FILE!')"
if errorlevel 1 (
	echo Error: failed to download !ARCHIVE_URL!
	goto fail
)

echo Extracting !ARCHIVE_FILE!
powershell -NoProfile -Command "Expand-Archive -LiteralPath '!ARCHIVE_FILE!' -DestinationPath '!WORK_DIR!' -Force"
if errorlevel 1 (
	echo Error: failed to extract !ARCHIVE_FILE!
	goto fail
)

if not exist "!EXTRACTED_DIR!" (
	for /d %%D in ("!WORK_DIR!\*") do if exist "%%~D\c2fb.bas" set "EXTRACTED_DIR=%%~D"
)
if not exist "!EXTRACTED_DIR!\c2fb.bas" (
	echo Error: c2fb.bas not found after extraction.
	goto fail
)
if exist "!SOURCE_DIR!" rmdir /S /Q "!SOURCE_DIR!"
move "!EXTRACTED_DIR!" "!SOURCE_DIR!" >nul
if errorlevel 1 (
	echo Error: failed to prepare source directory !SOURCE_DIR!
	goto fail
)

:have_source
if not exist "!SOURCE_DIR!\c2fb.bas" (
	echo Error: c2fb.bas not found in !SOURCE_DIR!
	goto fail
)

if "!COMPAT!"=="1" (
	echo Applying FreeBASIC compatibility patch...
	powershell -NoProfile -Command "Get-ChildItem -LiteralPath '!SOURCE_DIR!' -Recurse -File | Where-Object { $_.Extension -eq '.bas' -or $_.Extension -eq '.bi' } | ForEach-Object { $p=$_.FullName; $t=[IO.File]::ReadAllText($p); if($t -match 'Private Declare'){ [IO.File]::WriteAllText($p, ($t -replace 'Private Declare','Declare')) } }"
	if errorlevel 1 (
		echo Error: failed to patch sources for current FreeBASIC compiler.
		goto fail
	)
)

set "BUILD_DIR=!SOURCE_DIR!\build"
set "LOG_FILE=!BUILD_DIR!\build.log"
if not exist "!BUILD_DIR!" mkdir "!BUILD_DIR!"

echo Building c2fb...
pushd "!SOURCE_DIR!"
echo fbc -w all -x "!BUILD_DIR!\c2fb.exe" c2fb.bas > "!LOG_FILE!"
"!FBC_EXE!" -w all -x "!BUILD_DIR!\c2fb.exe" c2fb.bas >>"!LOG_FILE!" 2>&1
set "BUILD_RC=!ERRORLEVEL!"
if "!BUILD_RC!"=="0" if "!BUILD_ALL!"=="1" if exist "api_routes.bas" (
	echo fbc -w all -x "!BUILD_DIR!\api_routes.exe" api_routes.bas >>"!LOG_FILE!"
	"!FBC_EXE!" -w all -x "!BUILD_DIR!\api_routes.exe" api_routes.bas >>"!LOG_FILE!" 2>&1
	set "BUILD_RC=!ERRORLEVEL!"
)
popd
type "!LOG_FILE!"
if not "!BUILD_RC!"=="0" (
	echo Build failed with code !BUILD_RC!
	goto fail
)

echo.
echo Build finished: !BUILD_DIR!\c2fb.exe
echo Log: !LOG_FILE!
endlocal
exit /B 0

:try_fbc
if defined FBC_EXE exit /B 0
if exist "%~1" (
	set "FBC_EXE=%~1"
	exit /B 0
)
for /f "delims=" %%P in ('where %~nx1 2^>nul') do set "FBC_EXE=%%P"
exit /B 0

:usage
echo Usage: DownloadAndBuild.bat [-compiler path] [-url repo_url] [-ref tag^|commit^|branch] [-32 ^| -64] [-all] [-keep] [-no-compat]
echo.
echo Environment variables: FBC, C2FB_REPO_URL, C2FB_BRANCH
endlocal
exit /B 0

:fail
echo.
echo c2fb download/build failed.
endlocal
exit /B 1
