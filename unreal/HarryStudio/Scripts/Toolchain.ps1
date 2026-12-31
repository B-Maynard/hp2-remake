# Standalone setup for the UE 5.9 comparison. Dot-sourcing only loads the checks.
param([switch]$Setup)

function Find-HarrySdk {
    $roots = @()
    foreach ($key in 'HKLM:\SOFTWARE\Microsoft\Windows Kits\Installed Roots',
                     'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows Kits\Installed Roots') {
        $roots += (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).KitsRoot10
    }
    $roots += Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10'
    foreach ($root in ($roots | Where-Object { $_ } | Select-Object -Unique)) {
        $folders = Get-ChildItem -LiteralPath "$root\Include" -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^10\.0\.\d+\.\d+$' } |
            Sort-Object { [version]$_.Name } -Descending
        foreach ($folder in $folders) {
            $v = $folder.Name
            if ([version]$v -lt [version]'10.0.22621.0') { continue }
            if ((Test-Path -LiteralPath "$root\Include\$v\um\Windows.h") -and
                (Test-Path -LiteralPath "$root\Include\$v\ucrt\stdio.h") -and
                (Test-Path -LiteralPath "$root\Lib\$v\um\x64\kernel32.lib") -and
                (Test-Path -LiteralPath "$root\Lib\$v\ucrt\x64\ucrt.lib") -and
                (Test-Path -LiteralPath "$root\bin\$v\x64\rc.exe")) { return $v }
        }
    }
}

# Unreal's SwarmInterface needs the native .NET Framework SDK. The bundled
# dotnet SDK and a Framework runtime alone do not provide these files.
function Find-HarryNetFxSdk {
    foreach ($version in '4.8.1','4.8','4.7.2','4.7.1','4.7','4.6.2','4.6.1','4.6') {
        foreach ($branch in 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Microsoft SDKs\NETFXSDK',
                            'HKLM:\SOFTWARE\Microsoft\Microsoft SDKs\NETFXSDK') {
            $entry = Get-ItemProperty -LiteralPath "$branch\$version" -ErrorAction SilentlyContinue
            $root = $entry.KitsInstallationFolder
            if ($root -and (Test-Path -LiteralPath "$root\Include\um\mscoree.h" -PathType Leaf) -and
                (Test-Path -LiteralPath "$root\Lib\um\x64\mscoree.lib" -PathType Leaf)) {
                return $version
            }
        }
    }
}

function Find-HarryVisualStudio([switch]$RequireCompiler) {
    $finder = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (!(Test-Path -LiteralPath $finder)) { return }
    $options = @('-products','*','-version','[17.14,19.0)','-latest','-property','installationPath')
    if ($RequireCompiler) {
        $options += @('-requires','Microsoft.VisualStudio.Component.VC.Tools.x86.x64')
    }
    & $finder @options | Select-Object -First 1
}

function Test-HarryTools {
    $sdk = Find-HarrySdk
    $vs = Find-HarryVisualStudio -RequireCompiler
    if ($sdk) { Write-Host "Windows SDK $sdk detected" }
    else { Write-Warning 'No complete Windows x64 SDK detected. UE 5.9 needs 10.0.22621.0 or newer.' }
    if ($vs) { Write-Host "MSVC x64 tools detected in $vs" }
    else { Write-Warning 'MSVC x64 tools for Visual Studio 2026 or 2022 17.14 were not detected.' }
    $netfx = Find-HarryNetFxSdk
    if ($netfx) { Write-Host ".NET Framework $netfx SDK detected (NETFXSDK)" }
    else { Write-Warning 'Unreal SwarmInterface needs the .NET Framework SDK. Select .NET Framework 4.8 SDK in Individual components.' }
    return [bool]($sdk -and $vs -and $netfx)
}

function Start-HarrySetup {
    Write-Host 'Harry UE 5.9 setup v2 / Windows SDK, MSVC and .NET Framework SDK' -ForegroundColor Cyan
    if (Test-HarryTools) {
        Write-Host 'Tools detected. Run Build and Run Unreal.cmd in the original Harry Comparison folder.' -ForegroundColor Green
        return
    }
    $instance = Find-HarryVisualStudio -RequireCompiler
    if (!$instance) { $instance = Find-HarryVisualStudio }
    $components = @()
    if (!(Find-HarrySdk)) { $components += 'Microsoft.VisualStudio.Component.Windows11SDK.26100' }
    if (!(Find-HarryNetFxSdk)) { $components += 'Microsoft.Net.Component.4.8.SDK' }
    if (!(Find-HarryVisualStudio -RequireCompiler)) {
        $components += 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64'
        if (!$instance) {
            $components += 'Microsoft.VisualStudio.Workload.VCTools'
            $components += 'Microsoft.VisualStudio.Component.VC.14.50.18.0.x86.x64'
        }
    }
    if ($instance) { Write-Host "Opening Microsoft Installer to add missing components to $instance" }
    else { Write-Host 'This will download the Visual Studio 2026 Build Tools installer directly from Microsoft.' }
    Write-Host 'Review the listed components and disk space in the installer before selecting Install or Modify.'
    $components | ForEach-Object { Write-Host "  $_" }
    if ((Read-Host 'Open Microsoft setup now? [Y/N]') -notin @('y','yes')) {
        Write-Host 'Cancelled. No changes made.'
        return
    }
    $tempDir = $null
    try {
        if ($instance) {
            $exe = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\setup.exe'
            $options = 'modify --installPath "' + $instance + '"'
        } else {
            $tempDir = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path $tempDir | Out-Null
            $exe = Join-Path $tempDir 'vs_BuildTools.exe'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -UseBasicParsing -Uri 'https://aka.ms/vs/18/stable/vs_buildtools.exe' -OutFile $exe
            $options = '--wait'
        }
        $signature = Get-AuthenticodeSignature -LiteralPath $exe
        if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '(^|,\s*)CN=Microsoft Corporation(,|$)') {
            throw 'Could not verify the Microsoft signature. Setup was not launched.'
        }
        foreach ($component in $components) { $options += " --add $component" }
        $process = Start-Process -FilePath $exe -ArgumentList $options -Wait -PassThru
        if ($process.ExitCode -in @(3010,1641)) {
            Write-Host 'Restart Windows, then run Set Up Unreal Tools.cmd again to verify the installation.'
            return
        }
        if ($process.ExitCode -ne 0) { throw "Microsoft setup returned $($process.ExitCode)." }
        if (!(Test-HarryTools)) { throw 'Finish Microsoft setup and rerun this check. Some components are still missing.' }
        Write-Host 'Ready. Run Build and Run Unreal.cmd in the original Harry Comparison folder.' -ForegroundColor Green
    } finally {
        if ($tempDir -and (Test-Path -LiteralPath $exe)) { Remove-Item -LiteralPath $exe -ErrorAction SilentlyContinue }
        if ($tempDir -and (Test-Path -LiteralPath $tempDir)) { [IO.Directory]::Delete($tempDir) }
    }
}

if ($Setup) {
    $ErrorActionPreference = 'Stop'
    try { Start-HarrySetup }
    catch {
        Write-Host $_.Exception.Message -ForegroundColor Red
        Write-Host 'See Setup.txt for manual setup, including the .NET Framework 4.8 SDK for SwarmInterface.'
        exit 1
    }
}
