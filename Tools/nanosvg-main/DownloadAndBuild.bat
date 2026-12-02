@echo off
set "GITHUB_LIB_TOOL_DIR=%~dp0"
call "%~dp0..\GitHubLibs\GitHubLib.bat" nanosvg %*
exit /B %ERRORLEVEL%
