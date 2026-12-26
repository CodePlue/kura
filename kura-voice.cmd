@echo off
setlocal
set "DIR=%~dp0"
if exist "%DIR%kura.exe" (
    "%DIR%kura.exe" --voice-daemon %*
    exit /b %ERRORLEVEL%
)
kura.exe --voice-daemon %*
exit /b %ERRORLEVEL%
