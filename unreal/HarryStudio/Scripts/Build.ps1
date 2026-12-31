# Windows PowerShell 5.1. All paths are relative to the extracted kit.
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$kit = Split-Path -Parent $project
$uproject = Join-Path $project 'HarryComparison.uproject'
$logs = Join-Path $kit 'StudioLogs'
$archive = Join-Path $kit 'StudioOutput'
$game = Join-Path $archive 'Windows\HarryComparison.exe'
$attempts = [Collections.Generic.List[string]]::new()

function Find-Unreal {
    $override = Join-Path $kit 'UnrealPath.txt'
    if (Test-Path -LiteralPath $override) {
        $attempts.Add((Get-Content -LiteralPath $override -Raw).Trim().Trim('"'))
    } elseif ($env:UE_ROOT) {
        $attempts.Add($env:UE_ROOT)
    } else {
        $db = Join-Path $env:ProgramData 'Epic\UnrealEngineLauncher\LauncherInstalled.dat'
        if (Test-Path -LiteralPath $db) {
            $installs = (Get-Content -LiteralPath $db -Raw | ConvertFrom-Json).InstallationList
            foreach ($item in $installs) {
                if ($item.AppName -eq 'UE_5.9') { $attempts.Add($item.InstallLocation) }
            }
        }
        $reg = Get-ItemProperty 'HKLM:\SOFTWARE\EpicGames\Unreal Engine\5.9' -ErrorAction SilentlyContinue
        if ($reg.InstalledDirectory) { $attempts.Add($reg.InstalledDirectory) }
        $attempts.Add((Join-Path $env:ProgramFiles 'Epic Games\UE_5.9'))
        foreach ($drive in Get-PSDrive -PSProvider FileSystem) {
            $attempts.Add((Join-Path $drive.Root 'Epic Games\UE_5.9'))
            $attempts.Add((Join-Path $drive.Root 'UE_5.9'))
        }
    }
    foreach ($candidate in $attempts) {
        if (!$candidate) { continue }
        $folder = Join-Path $candidate 'Engine'
        if ((Test-Path -LiteralPath "$folder\Binaries\Win64\UnrealEditor-Cmd.exe") -and
            (Test-Path -LiteralPath "$folder\Build\BatchFiles\Build.bat") -and
            (Test-Path -LiteralPath "$folder\Build\BatchFiles\RunUAT.bat")) {
            return $folder
        }
    }
    throw 'Install UE 5.9 with Windows support in Epic Games Launcher. For a custom install, put the full UE_5.9 folder path in UnrealPath.txt beside this launcher.'
}

# Worker processes may outlive a single job. Compare CPU times between samples
# and report activity without treating a quiet log as a timeout.
function Wait-HarryBuild($Process, [string]$Phase) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $previous = @{}
    while (!$Process.WaitForExit(30000)) {
        $current = @{}
        $busy = 0
        foreach ($worker in @(Get-Process -Name ShaderCompileWorker -ErrorAction SilentlyContinue)) {
            $cpu = $worker.CPU
            if ($null -ne $cpu) {
                $current[$worker.Id] = $cpu
                if ($previous.ContainsKey($worker.Id) -and $cpu -gt $previous[$worker.Id]) { $busy++ }
            }
        }
        $activity = "Shader workers on this PC: $($current.Count)"
        if ($previous.Count -gt 0 -and $current.Count -gt 0) {
            $activity += " ($busy continuing workers used CPU since the last check)"
        }
        $previous = $current
        Write-Host ("[{0:mm\:ss}] {1} still running. {2}." -f $timer.Elapsed, $Phase, $activity) -ForegroundColor Cyan
    }
}

function Invoke-Tool([string]$Exe, [string]$Options, [string]$Step, [int]$TimeoutSeconds=0) {
    Write-Host ("---- " + $Step) -ForegroundColor Cyan
    if ($Exe.EndsWith('.bat')) {
        $Options = '/d /s /c ""' + $Exe + '" ' + $Options + '"'
        $Exe = $env:ComSpec
    }
    $proc = Start-Process -FilePath $Exe -ArgumentList $Options -WorkingDirectory $kit -NoNewWindow -PassThru
    $null = $proc.Handle
    if ($TimeoutSeconds -gt 0) {
        if (!$proc.WaitForExit($TimeoutSeconds * 1000)) {
            $proc.Kill()
            throw "$Step timed out. See StudioLogs."
        }
    } elseif ($Step -like '2/4*' -or $Step -like '3/4*') {
        Wait-HarryBuild $proc $Step.Substring(0,3)
    } else { $proc.WaitForExit() }
    if ($proc.ExitCode -ne 0) { throw "$Step failed with exit code $($proc.ExitCode). See StudioLogs." }
}

function Build-Comparison {
    Write-Host "Harry   /   UE5 Remaster   /   Win64"
    if (![Environment]::Is64BitOperatingSystem) { throw 'Windows x64 is required.' }
    if ($kit.Length -gt 95) { throw 'Please extract to a short path such as C:\Harry and try again.' }
    foreach ($file in 'Harry.stage','HarryEdit.stage','Harry0.hd.png','Harry1.hd.png','Harry2.hd.png') {
        if (!(Test-Path -LiteralPath "$kit\media\opening-v9\$file")) { throw "Missing $file. The HarryStudio and media folders must be next to each other in the original Harry Comparison folder." }
    }
    $engine = Find-Unreal
    Write-Host "Using $engine"
    . (Join-Path $PSScriptRoot 'Toolchain.ps1')
    if (!(Test-HarryTools)) {
        Write-Warning 'Run Set Up Unreal Tools.cmd to install missing prerequisites. UnrealBuildTool will check any custom toolchain.'
    }
    $batch = "$engine\Build\BatchFiles"
    $editor = "$engine\Binaries\Win64\UnrealEditor-Cmd.exe"
    $marker = "$project\Saved\Prepared.txt"
    New-Item -ItemType Directory -Force -Path "$project\Saved","$project\Content" | Out-Null
    Set-Content -LiteralPath $marker -Value 'Pending'
    Invoke-Tool "$batch\Build.bat" "HarryComparisonEditor Win64 Development -Project=`"$uproject`" -WaitMutex -NoHotReloadFromIDE -Log=`"$logs\Compile.log`"" '1/4   Compiling the editor module'
    $prepare = (Join-Path $project 'Scripts/prepare.py').Replace('\', '/')
    # MaterialEditingLibrary.recompile_material needs an active renderer even in a commandlet.
    Write-Host 'First-time SM6 shader compilation can take several minutes. Keep this window open.'
    $prepareLog = Join-Path $logs 'Prepare.log'
    try {
        Invoke-Tool $editor "`"$uproject`" -run=pythonscript -script=`"$prepare`" -unattended -nop4 -nosplash -AllowCommandletRendering -dx12 -sm6 -stdout -FullStdOutLogOutput -abslog=`"$prepareLog`"" '2/4   Preparing models and materials (DirectX 12 / SM6)'
        if ((Get-Content -LiteralPath $marker -Raw).Trim() -ne 'OK') { throw 'Preparation did not finish.' }
    } catch {
        $message = $_.Exception.Message
        if (Test-Path -LiteralPath $prepareLog) {
            # Prefer the traceback over Unreal's generic commandlet exit code and shutdown messages.
            $details = @(Select-String -LiteralPath $prepareLog -Pattern 'LogPython: Error:' -ErrorAction SilentlyContinue |
                ForEach-Object { $_.Line -replace '^.*?LogPython: Error:\s*', '' } | Select-Object -Unique | Select-Object -Last 10)
            if (!$details.Count) {
                $details = @(Select-String -LiteralPath $prepareLog -Pattern ': Error:|Fatal error:|Unhandled Exception|error X[0-9]{4}:|crashed FXC' -ErrorAction SilentlyContinue |
                    Select-Object -First 5 -ExpandProperty Line)
            }
            foreach ($detail in $details) { Write-Host $detail -ForegroundColor Yellow }
        }
        throw "$message Preparation log: $prepareLog"
    }
    foreach ($name in 'M_Uniform','M_Knit','M_Skin','M_Locks','M_Hands','M_Rims','M_Lenses') {
        if (!(Test-Path -LiteralPath "$project\Content\Studio\$name.uasset")) {
            throw "The portrait material $name was not saved. See $prepareLog"
        }
    }
    $shaderProblems = Select-String -LiteralPath $prepareLog -Pattern 'Failed to compile Material.*(/Game/Studio/|M_Lenses|M_Locks)' -ErrorAction SilentlyContinue
    if ($shaderProblems) { throw "One of the portrait shaders failed to compile. See $prepareLog" }
    Invoke-Tool "$batch\RunUAT.bat" "BuildCookRun -project=`"$uproject`" -noP4 -platform=Win64 -clientconfig=Development -build -cook -map=/Engine/Maps/Entry -stage -pak -archive -archivedirectory=`"$archive`" -unattended -utf8output -prereqs -nodebuginfo" '3/4   Building, cooking shaders and packaging for Windows'
    $inner = "$archive\Windows\HarryComparison\Binaries\Win64\HarryComparison.exe"
    if (!(Test-Path -LiteralPath $game) -or !(Test-Path -LiteralPath $inner)) { throw "Missing Windows executable in $archive." }
    $checkLog = "$logs\Playback-$([Guid]::NewGuid().ToString('N')).log"
    Invoke-Tool $inner "-HarryCheck -nullrhi -nosound -unattended -nosplash -abslog=`"$checkLog`"" '4/4   Checking 3 variants, 146440 triangles and 11 clips' 180
    if (!(Select-String -LiteralPath $checkLog -SimpleMatch 'HARRY_UE_PASS 3 variants, 146440 portrait triangles, 11 paired clips' -Quiet)) {
        throw "Playback check did not pass. See $checkLog"
    }
    Write-Host "Ready. The complete build is in $archive\Windows" -ForegroundColor Green
    Start-Process -FilePath $game -WorkingDirectory "$archive\Windows" -ArgumentList '-windowed -ResX=1440 -ResY=810'
}

New-Item -ItemType Directory -Force -Path $logs | Out-Null
Start-Transcript -LiteralPath "$logs\Build.txt" -Force | Out-Null
try { Build-Comparison }
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host "Build logs are in $logs"
    exit 1
}
finally { Stop-Transcript | Out-Null }
