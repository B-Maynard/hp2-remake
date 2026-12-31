@echo off
setlocal
pushd "%~dp0" || exit /b 1
if exist "StudioOutput\Windows\HarryComparison.exe" (
  start "" "StudioOutput\Windows\HarryComparison.exe" -windowed -ResX=1440 -ResY=810 %*
) else (
  call "Build UE5 Remaster.cmd"
)
popd
