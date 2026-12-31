@echo off
setlocal
pushd "%~dp0" || exit /b 1
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0HarryStudio\Scripts\Build.ps1"
set "result=%errorlevel%"
if not "%result%"=="0" (
  echo.
  echo The build did not finish. See the message above and the StudioLogs folder.
  pause
)
popd
exit /b %result%
