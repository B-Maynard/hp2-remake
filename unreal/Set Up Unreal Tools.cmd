@echo off
setlocal
pushd "%~dp0" || exit /b 1
powershell.exe -NoProfile -NoLogo -ExecutionPolicy Bypass -File "%~dp0HarryComparison\Scripts\Toolchain.ps1" -Setup
set "result=%errorlevel%"
popd
pause
exit /b %result%
