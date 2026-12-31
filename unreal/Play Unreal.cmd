@echo off
setlocal
pushd "%~dp0" || exit /b 1
if exist "Output\Windows\HarryComparison.exe" (
  start "" "Output\Windows\HarryComparison.exe" -windowed -ResX=1440 -ResY=810 %*
) else (
  call "Build and Run Unreal.cmd"
)
popd
