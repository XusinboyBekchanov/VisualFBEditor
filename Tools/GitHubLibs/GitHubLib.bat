@echo off
setlocal EnableExtensions EnableDelayedExpansion

set "MODE=%~1"
if "%MODE%"=="" goto usage
shift

set "COMMON_DIR=%~dp0"
set "IDE_DIR=%COMMON_DIR%..\..\"
set "BITS=auto"
set "KEEP=0"
set "NOCOPY=0"
set "INSTALL=0"
set "FBC_EXE="
set "CC_EXE="
set "CXX_EXE="
set "FORCE_CC=0"
set "FORCE_CXX=0"
set "REPO_URL="
set "BRANCH="

if /I "%MODE%"=="thorvg" goto mode_ok
if /I "%MODE%"=="md4c" goto mode_ok
if /I "%MODE%"=="nanosvg" goto mode_ok
echo Unknown library: %MODE%
goto fail

:mode_ok
if /I "%MODE%"=="thorvg" (
	set "REPO_URL=https://github.com/thorvg/thorvg"
	set "BRANCH=v1.1.4"
	set "MARKER=meson.build"
)
if /I "%MODE%"=="md4c" (
	set "REPO_URL=https://github.com/mity/md4c"
	set "BRANCH=v0.6.0"
	set "MARKER=src\md4c.c"
)
if /I "%MODE%"=="nanosvg" (
	set "REPO_URL=https://github.com/memononen/nanosvg"
	set "BRANCH=239e102ec2c691f2902e20ace2ed36ee4a35cfe6"
	set "MARKER=src\nanosvg.h"
)

:parse_args
if "%~1"=="" goto parse_done
if /I "%~1"=="-compiler" goto arg_compiler
if /I "%~1"=="-cc" goto arg_cc
if /I "%~1"=="-cxx" goto arg_cxx
if /I "%~1"=="-url" goto arg_url
if /I "%~1"=="-branch" goto arg_branch
if /I "%~1"=="-ref" goto arg_branch
if /I "%~1"=="-64" (set "BITS=64" & shift & goto parse_args)
if /I "%~1"=="-32" (set "BITS=32" & shift & goto parse_args)
if /I "%~1"=="-keep" (set "KEEP=1" & shift & goto parse_args)
if /I "%~1"=="-no-copy" (set "NOCOPY=1" & shift & goto parse_args)
if /I "%~1"=="-install" (set "INSTALL=1" & shift & goto parse_args)
if /I "%~1"=="-h" goto usage
echo Unknown option: %~1
goto fail

:arg_compiler
shift
if "%~1"=="" goto fail
set "FBC_EXE=%~1"
shift
goto parse_args

:arg_cc
shift
if "%~1"=="" goto fail
set "CC_EXE=%~1"
set "FORCE_CC=1"
shift
goto parse_args

:arg_cxx
shift
if "%~1"=="" goto fail
set "CXX_EXE=%~1"
set "FORCE_CXX=1"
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
set "URL_PATH=%REPO_BASE%"
set "URL_PATH=%URL_PATH:https://=%"
set "URL_PATH=%URL_PATH:http://=%"
for /f "tokens=2,3 delims=/" %%A in ("%URL_PATH%") do set "REPO_NAME=%%B"
if not defined REPO_NAME set "REPO_NAME=%MODE%"
set "BRANCH_DIR=%BRANCH:/=-%"

rem The version is pinned (a tag or a commit); -ref takes another tag, commit or branch
set "ARCHIVE_URL=%REPO_BASE%/archive/%BRANCH%.zip"

if defined GITHUB_LIB_TOOL_DIR (
	for %%I in ("%GITHUB_LIB_TOOL_DIR%.") do set "TOOL_DIR=%%~fI"
) else (
	for %%I in ("%COMMON_DIR%..\%MODE%-main") do set "TOOL_DIR=%%~fI"
)
set "WORK_DIR=%TOOL_DIR%\workspace"
set "SOURCE_DIR=%WORK_DIR%\%MODE%"
set "EXTRACTED_DIR=%WORK_DIR%\%REPO_NAME%-%BRANCH_DIR%"
set "ARCHIVE_FILE=%WORK_DIR%\%MODE%-source.zip"
set "BUILD_DIR=%SOURCE_DIR%\build"
set "LOG_FILE=%BUILD_DIR%\build.log"

echo Library:   %MODE% (%BITS%)
echo Repository: %ARCHIVE_URL%

if defined FBC_EXE if exist "!FBC_EXE!" goto have_fbc
if defined FBC_EXE echo Warning: compiler not found: !FBC_EXE!
set "FBC_EXE="

if "%BITS%"=="32" goto find_fbc_32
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
	echo Error: FreeBASIC compiler not found. Use -compiler "path\to\fbc.exe".
	goto fail
)

:have_fbc
echo Compiler:  !FBC_EXE!
set "LIB_DIR="
for /f "delims=" %%L in ('""!FBC_EXE!" -print fblibdir 2^>nul"') do set "LIB_DIR=%%L"
if not defined LIB_DIR (
	echo Error: failed to query FreeBASIC library directory from !FBC_EXE!
	goto fail
)
for %%I in ("!LIB_DIR!\..\..\inc") do set "INC_DIR=%%~fI"
rem The outputs go to the folder of the tool (lib\<target> and inc); -install puts them into the compiler folders
for %%I in ("!LIB_DIR!") do set "LIB_TARGET=%%~nxI"
if "%INSTALL%"=="0" (
	set "LIB_DIR=%TOOL_DIR%\lib\!LIB_TARGET!"
	set "INC_DIR=%TOOL_DIR%\inc"
)
echo Lib dir:   !LIB_DIR!
echo Inc dir:   !INC_DIR!

if /I "%MODE%"=="nanosvg" goto no_cc_needed

if defined CC_EXE if exist "!CC_EXE!" goto have_cc
if defined CC_EXE (
	for %%P in ("!CC_EXE!") do where %%~nxP >nul 2>nul
	if not errorlevel 1 goto have_cc
)
set "CC_EXE="

if "%BITS%"=="32" goto find_cc_32
if defined W64DEVKIT64 call :try_cc "%W64DEVKIT64%\bin\gcc.exe"
call :try_cc "%ProgramFiles%\w64devkit64\bin\gcc.exe"
call :try_cc x86_64-w64-mingw32-gcc.exe
call :try_cc gcc.exe
goto cc_found

:find_cc_32
if defined W64DEVKIT32 call :try_cc "%W64DEVKIT32%\bin\gcc.exe"
call :try_cc "%ProgramFiles%\w64devkit32\bin\gcc.exe"
call :try_cc i686-w64-mingw32-gcc.exe
call :try_cc gcc.exe

:cc_found
if not defined CC_EXE (
	echo Error: matching C compiler not found. Use -cc "path\to\gcc.exe".
	goto fail
)

:have_cc
echo C compiler: !CC_EXE!
for %%P in ("!CC_EXE!") do set "AR_EXE=%%~dpPar.exe"
if not exist "!AR_EXE!" (
	for /f "delims=" %%A in ('where ar.exe 2^>nul') do set "AR_EXE=%%A"
)
if not exist "!AR_EXE!" (
	echo Error: ar.exe not found next to !CC_EXE! or in PATH.
	goto fail
)

if /I not "%MODE%"=="thorvg" goto have_cxx
if defined CXX_EXE if exist "!CXX_EXE!" goto have_cxx
if defined CXX_EXE (
	for %%P in ("!CXX_EXE!") do where %%~nxP >nul 2>nul
	if not errorlevel 1 goto have_cxx
)
set "CXX_EXE="

if "%BITS%"=="32" goto find_cxx_32
if defined W64DEVKIT64 call :try_cxx "%W64DEVKIT64%\bin\g++.exe"
call :try_cxx "%ProgramFiles%\w64devkit64\bin\g++.exe"
call :try_cxx x86_64-w64-mingw32-g++.exe
call :try_cxx g++.exe
goto cxx_found

:find_cxx_32
if defined W64DEVKIT32 call :try_cxx "%W64DEVKIT32%\bin\g++.exe"
call :try_cxx "%ProgramFiles%\w64devkit32\bin\g++.exe"
call :try_cxx i686-w64-mingw32-g++.exe
call :try_cxx g++.exe

:cxx_found
if not defined CXX_EXE (
	echo Error: matching C++ compiler not found. Use -cxx "path\to\g++.exe".
	goto fail
)

:have_cxx
if defined CXX_EXE echo C++ compiler: !CXX_EXE!

:no_cc_needed
if "%KEEP%"=="1" if exist "!SOURCE_DIR!\!MARKER!" goto have_source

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

if not exist "!EXTRACTED_DIR!\!MARKER!" (
	for /d %%D in ("!WORK_DIR!\*") do if exist "%%~D\!MARKER!" set "EXTRACTED_DIR=%%~D"
)
if not exist "!EXTRACTED_DIR!\!MARKER!" (
	echo Error: !MODE! sources not found after extraction.
	goto fail
)
if exist "!SOURCE_DIR!" rmdir /S /Q "!SOURCE_DIR!"
move "!EXTRACTED_DIR!" "!SOURCE_DIR!" >nul
if errorlevel 1 (
	echo Error: failed to prepare !SOURCE_DIR!
	goto fail
)

:have_source
if not exist "!BUILD_DIR!" mkdir "!BUILD_DIR!"
type nul > "!LOG_FILE!"

if /I "%MODE%"=="thorvg" goto build_thorvg
if /I "%MODE%"=="md4c" goto build_md4c
if /I "%MODE%"=="nanosvg" goto build_nanosvg

:build_md4c
echo Building md4c...
"!CC_EXE!" -O2 -I"!SOURCE_DIR!\src" -c "!SOURCE_DIR!\src\md4c.c" -o "!BUILD_DIR!\md4c.o" >>"!LOG_FILE!" 2>&1
if errorlevel 1 goto build_failed
"!AR_EXE!" rcs "!BUILD_DIR!\libmd4c.a" "!BUILD_DIR!\md4c.o" >>"!LOG_FILE!" 2>&1
if errorlevel 1 goto build_failed
"!CC_EXE!" -O2 -I"!SOURCE_DIR!\src" -c "!SOURCE_DIR!\src\md4c-html.c" -o "!BUILD_DIR!\md4c-html.o" >>"!LOG_FILE!" 2>&1
if errorlevel 1 goto build_failed
"!CC_EXE!" -O2 -I"!SOURCE_DIR!\src" -c "!SOURCE_DIR!\src\entity.c" -o "!BUILD_DIR!\entity.o" >>"!LOG_FILE!" 2>&1
if errorlevel 1 goto build_failed
"!AR_EXE!" rcs "!BUILD_DIR!\libmd4c-html.a" "!BUILD_DIR!\md4c-html.o" "!BUILD_DIR!\entity.o" >>"!LOG_FILE!" 2>&1
if errorlevel 1 goto build_failed
goto copy_md4c

:build_thorvg
echo Generating thorvg config.h...
set "TVG_VERSION=1.2.0"
for /f "tokens=2 delims='" %%V in ('findstr /C:"version :" "!SOURCE_DIR!\meson.build"') do set "TVG_VERSION=%%V"
> "!BUILD_DIR!\config.h" echo #define THORVG_VERSION_STRING "!TVG_VERSION!"
>>"!BUILD_DIR!\config.h" echo #define THORVG_THREAD_SUPPORT 1
>>"!BUILD_DIR!\config.h" echo #define THORVG_CPU_ENGINE_SUPPORT 1
>>"!BUILD_DIR!\config.h" echo #define THORVG_PARTIAL_RENDER_SUPPORT 1
>>"!BUILD_DIR!\config.h" echo #define THORVG_SVG_LOADER_SUPPORT 1
>>"!BUILD_DIR!\config.h" echo #define THORVG_LOTTIE_LOADER_SUPPORT 1
>>"!BUILD_DIR!\config.h" echo #define THORVG_SFNT_LOADER_SUPPORT 1
>>"!BUILD_DIR!\config.h" echo #define THORVG_TTF_LOADER_SUPPORT 1
>>"!BUILD_DIR!\config.h" echo #define THORVG_CAPI_BINDING_SUPPORT 1
>>"!BUILD_DIR!\config.h" echo #define THORVG_FILE_IO_SUPPORT 1
>>"!BUILD_DIR!\config.h" echo #define WIN32_LEAN_AND_MEAN 1

set "TVG_INC=-I!BUILD_DIR! -I!SOURCE_DIR!\inc -I!SOURCE_DIR!\src\common -I!SOURCE_DIR!\src\renderer -I!SOURCE_DIR!\src\renderer\cpu_engine -I!SOURCE_DIR!\src\modules -I!SOURCE_DIR!\src\modules\raw -I!SOURCE_DIR!\src\modules\svg -I!SOURCE_DIR!\src\modules\sfnt -I!SOURCE_DIR!\src\modules\lottie -I!SOURCE_DIR!\src\bindings\capi"
set "OBJS="
set "OBJ_INDEX=0"
echo Building thorvg...
for %%F in ("!SOURCE_DIR!\src\common\*.cpp" "!SOURCE_DIR!\src\renderer\*.cpp" "!SOURCE_DIR!\src\renderer\cpu_engine\*.cpp" "!SOURCE_DIR!\src\modules\raw\*.cpp" "!SOURCE_DIR!\src\modules\svg\*.cpp" "!SOURCE_DIR!\src\modules\sfnt\*.cpp" "!SOURCE_DIR!\src\modules\lottie\*.cpp" "!SOURCE_DIR!\src\bindings\capi\*.cpp") do (
	if /I not "%%~nxF"=="tvgSwRasterSimd.cpp" (
		call :compile_cpp "%%~F"
		if errorlevel 1 goto build_failed
	)
)
"!AR_EXE!" rcs "!BUILD_DIR!\libthorvg.a" !OBJS! >>"!LOG_FILE!" 2>&1
if errorlevel 1 goto build_failed
goto copy_thorvg

:build_nanosvg
echo nanosvg is header-only; no static library is needed.
goto copy_nanosvg

:compile_cpp
set /A OBJ_INDEX+=1
set "OBJ=!BUILD_DIR!\obj_!OBJ_INDEX!.o"
"!CXX_EXE!" -std=c++14 -O2 -DTVG_STATIC -DNOMINMAX !TVG_INC! -c "%~1" -o "!OBJ!" >>"!LOG_FILE!" 2>&1
if errorlevel 1 exit /B 1
set "OBJS=!OBJS! "!OBJ!""
exit /B 0

:copy_md4c
if "%NOCOPY%"=="1" goto done_ok
echo Copying md4c outputs to !LIB_DIR! and !INC_DIR!...
if not exist "!LIB_DIR!" mkdir "!LIB_DIR!" 2>nul
if not exist "!INC_DIR!" mkdir "!INC_DIR!" 2>nul
copy /Y "!BUILD_DIR!\libmd4c.a" "!LIB_DIR!" >nul
copy /Y "!BUILD_DIR!\libmd4c-html.a" "!LIB_DIR!" >nul
copy /Y "!SOURCE_DIR!\src\md4c.h" "!INC_DIR!" >nul
copy /Y "!SOURCE_DIR!\src\md4c-html.h" "!INC_DIR!" >nul
copy /Y "!SOURCE_DIR!\src\entity.h" "!INC_DIR!" >nul
goto done_ok

:copy_thorvg
if "%NOCOPY%"=="1" goto done_ok
echo Copying thorvg outputs to !LIB_DIR! and !INC_DIR!...
if not exist "!LIB_DIR!" mkdir "!LIB_DIR!" 2>nul
if not exist "!INC_DIR!" mkdir "!INC_DIR!" 2>nul
for /f "tokens=1 delims=." %%M in ("!TVG_VERSION!") do set "TVG_MAJOR=%%M"
if not exist "!INC_DIR!\thorvg-!TVG_MAJOR!" mkdir "!INC_DIR!\thorvg-!TVG_MAJOR!" 2>nul
copy /Y "!BUILD_DIR!\libthorvg.a" "!LIB_DIR!" >nul
copy /Y "!SOURCE_DIR!\inc\thorvg.h" "!INC_DIR!" >nul
copy /Y "!SOURCE_DIR!\inc\thorvg.h" "!INC_DIR!\thorvg-!TVG_MAJOR!" >nul
if exist "!SOURCE_DIR!\src\bindings\capi\thorvg_capi.h" copy /Y "!SOURCE_DIR!\src\bindings\capi\thorvg_capi.h" "!INC_DIR!" >nul
if exist "!SOURCE_DIR!\src\modules\lottie\thorvg_lottie.h" (
	copy /Y "!SOURCE_DIR!\src\modules\lottie\thorvg_lottie.h" "!INC_DIR!" >nul
	copy /Y "!SOURCE_DIR!\src\modules\lottie\thorvg_lottie.h" "!INC_DIR!\thorvg-!TVG_MAJOR!" >nul
)
goto done_ok

:copy_nanosvg
if "%NOCOPY%"=="1" goto done_ok
echo Copying nanosvg headers to !INC_DIR!...
if not exist "!INC_DIR!" mkdir "!INC_DIR!" 2>nul
copy /Y "!SOURCE_DIR!\src\nanosvg.h" "!INC_DIR!" >nul
copy /Y "!SOURCE_DIR!\src\nanosvgrast.h" "!INC_DIR!" >nul
if exist "!SOURCE_DIR!\LICENSE.txt" copy /Y "!SOURCE_DIR!\LICENSE.txt" "!INC_DIR!\nanosvg-LICENSE.txt" >nul
goto done_ok

:done_ok
type "!LOG_FILE!"
echo.
echo Finished %MODE%: !SOURCE_DIR!
if "%NOCOPY%"=="0" if "%INSTALL%"=="0" (
	echo Library folder: !LIB_DIR!
	echo Include folder: !INC_DIR!
	echo Use them with fbc -p "!LIB_DIR!" -i "!INC_DIR!", or run again with -install to put them into the compiler folders.
)
endlocal
exit /B 0

:build_failed
type "!LOG_FILE!"
echo.
echo Build failed for %MODE%.
goto fail

:try_fbc
if defined FBC_EXE exit /B 0
if "%~1"=="" exit /B 0
if exist "%~1" (
	set "FBC_EXE=%~1"
	exit /B 0
)
for /f "delims=" %%P in ('where %~nx1 2^>nul') do set "FBC_EXE=%%P"
exit /B 0

:try_cc
if defined CC_EXE exit /B 0
if "%~1"=="" exit /B 0
set "CAND=%~1"
set "FOUND_CC="
if exist "!CAND!" set "FOUND_CC=!CAND!"
if not defined FOUND_CC for /f "delims=" %%P in ('where %~nx1 2^>nul') do if not defined FOUND_CC set "FOUND_CC=%%P"
if not defined FOUND_CC exit /B 0
if "%FORCE_CC%"=="1" (
	set "CC_EXE=!FOUND_CC!"
	exit /B 0
)
set "MACHINE_CC="
for /f "delims=" %%M in ('"!FOUND_CC!" -dumpmachine 2^>nul') do set "MACHINE_CC=%%M"
if "%BITS%"=="64" (
	if "!MACHINE_CC:x86_64=!"=="!MACHINE_CC!" if "!MACHINE_CC:amd64=!"=="!MACHINE_CC!" exit /B 0
) else (
	if "!MACHINE_CC:i686=!"=="!MACHINE_CC!" if "!MACHINE_CC:i386=!"=="!MACHINE_CC!" exit /B 0
)
set "CC_EXE=!FOUND_CC!"
exit /B 0

:try_cxx
if defined CXX_EXE exit /B 0
if "%~1"=="" exit /B 0
set "CAND=%~1"
set "FOUND_CXX="
if exist "!CAND!" set "FOUND_CXX=!CAND!"
if not defined FOUND_CXX for /f "delims=" %%P in ('where %~nx1 2^>nul') do if not defined FOUND_CXX set "FOUND_CXX=%%P"
if not defined FOUND_CXX exit /B 0
if "%FORCE_CXX%"=="1" (
	set "CXX_EXE=!FOUND_CXX!"
	exit /B 0
)
set "MACHINE_CXX="
for /f "delims=" %%M in ('"!FOUND_CXX!" -dumpmachine 2^>nul') do set "MACHINE_CXX=%%M"
if "%BITS%"=="64" (
	if "!MACHINE_CXX:x86_64=!"=="!MACHINE_CXX!" if "!MACHINE_CXX:amd64=!"=="!MACHINE_CXX!" exit /B 0
) else (
	if "!MACHINE_CXX:i686=!"=="!MACHINE_CXX!" if "!MACHINE_CXX:i386=!"=="!MACHINE_CXX!" exit /B 0
)
set "CXX_EXE=!FOUND_CXX!"
exit /B 0

:usage
echo Usage: GitHubLib.bat thorvg^|md4c^|nanosvg [-compiler path] [-cc path] [-cxx path] [-url url] [-ref tag^|commit^|branch] [-32 ^| -64] [-keep] [-no-copy] [-install]
echo.
echo Builds a pinned version of the library into the lib\^<target^> and inc folders of the tool.
echo -install puts the outputs into the library/include folders of the FreeBASIC compiler instead.
endlocal
exit /B 0

:fail
echo.
echo %MODE% download/build failed.
endlocal
exit /B 1
