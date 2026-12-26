#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

# Kura Windows installer (per-user, no admin required)
# Supports:
#   1. Local install from repo or extracted release zip:
#        powershell -ExecutionPolicy Bypass -File .\packaging\windows\install.ps1
#   2. One-line remote install from latest GitHub Release:
#        irm https://raw.githubusercontent.com/CodePlue/kura/main/packaging/windows/install.ps1 | iex

$Repo = if ($env:KURA_REPO) { $env:KURA_REPO } else { 'CodePlue/kura' }
$AppName = 'Kura'
$AppVersion = '0.2.0'
$InstallDir = Join-Path $env:LOCALAPPDATA 'Programs\Kura'
$StartMenuDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
$UninstallReg = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Kura'

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { '' }
$TempDir = $null

function Find-LocalRoot {
    $candidates = @()
    if ($ScriptDir) {
        $candidates += $ScriptDir
        $p1 = Split-Path -Parent $ScriptDir
        if ($p1) {
            $candidates += $p1
            $p2 = Split-Path -Parent $p1
            if ($p2) { $candidates += $p2 }
        }
    }
    $candidates += (Get-Location).Path
    foreach ($c in $candidates) {
        if ($c -and ((Test-Path (Join-Path $c 'kura.exe')) -or (Test-Path (Join-Path $c 'osk.exe'))) -and (Test-Path (Join-Path $c 'data'))) {
            return $c
        }
    }
    return $null
}

try {
    $Arch = $env:PROCESSOR_ARCHITECTURE
    if ($Arch -eq 'ARM64') {
        Write-Warning "Detected ARM64 Windows. Prebuilt Kura releases target x64 (AMD64) and will run via x64 emulation."
    } elseif ($Arch -and $Arch -ne 'AMD64') {
        Write-Error "Unsupported CPU architecture '$Arch'. Kura prebuilt Windows releases require 64-bit Windows (AMD64 or ARM64 with x64 emulation)."
        exit 1
    }

    $SrcRoot = Find-LocalRoot
    if ($SrcRoot) {
        Write-Host "Installing Kura from local directory: $SrcRoot"
    } else {
        Write-Host "Downloading latest Kura release from github.com/$Repo..."
        $TempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("kura-install-" + [Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Force -Path $TempDir | Out-Null
        $ZipPath = Join-Path $TempDir 'kura-windows-x86_64.zip'
        $Url = "https://github.com/$Repo/releases/latest/download/kura-windows-x86_64.zip"
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $Url -OutFile $ZipPath -UseBasicParsing
        $ExtractDir = Join-Path $TempDir 'extract'
        Expand-Archive -Path $ZipPath -DestinationPath $ExtractDir -Force
        if (Test-Path (Join-Path $ExtractDir 'kura.exe')) {
            $SrcRoot = $ExtractDir
        } elseif (Test-Path (Join-Path $ExtractDir 'kura\kura.exe')) {
            $SrcRoot = Join-Path $ExtractDir 'kura'
        } else {
            throw 'Downloaded archive did not contain kura.exe'
        }
    }

    # Stop any running Kura instance before replacing binary
    Get-Process -Name 'kura' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 200

    New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
    $DataDst = Join-Path $InstallDir 'data'
    New-Item -ItemType Directory -Force -Path $DataDst | Out-Null

    $ExeSrc = if (Test-Path (Join-Path $SrcRoot 'kura.exe')) { Join-Path $SrcRoot 'kura.exe' } else { Join-Path $SrcRoot 'osk.exe' }
    Copy-Item -Force $ExeSrc (Join-Path $InstallDir 'kura.exe')

    $VoiceSrc = @(
        (Join-Path $SrcRoot 'bin\kura-voice.cmd'),
        (Join-Path $SrcRoot 'kura-voice.cmd')
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($VoiceSrc) {
        Copy-Item -Force $VoiceSrc (Join-Path $InstallDir 'kura-voice.cmd')
    } else {
        "@echo off`r`n`"%~dp0kura.exe`" --voice-daemon %*`r`n" | Set-Content -Encoding ASCII (Join-Path $InstallDir 'kura-voice.cmd')
    }

    Copy-Item -Recurse -Force (Join-Path $SrcRoot 'data\*') $DataDst

    $IconSrc = @(
        (Join-Path $SrcRoot 'assets\icons\kura.ico'),
        (Join-Path $SrcRoot 'icons\kura.ico'),
        (Join-Path $SrcRoot 'kura.ico')
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    $IconDst = Join-Path $InstallDir 'kura.ico'
    if ($IconSrc) {
        Copy-Item -Force $IconSrc $IconDst
    }

    $UninstSrc = @(
        (Join-Path $SrcRoot 'packaging\windows\uninstall.ps1'),
        (Join-Path $SrcRoot 'uninstall.ps1')
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    $UninstDst = Join-Path $InstallDir 'uninstall.ps1'
    if ($UninstSrc) {
        Copy-Item -Force $UninstSrc $UninstDst
    }

    # Query version from installed binary if available
    try {
        $verOut = & (Join-Path $InstallDir 'kura.exe') --version 2>$null
        if ($verOut -match '(\d+\.\d+\.\d+)') { $AppVersion = $Matches[1] }
    } catch {}

    # Create Start Menu shortcuts so Kura appears immediately in Windows Search
    $Wsh = New-Object -ComObject WScript.Shell
    $MainLnk = $Wsh.CreateShortcut((Join-Path $StartMenuDir 'Kura.lnk'))
    $MainLnk.TargetPath = Join-Path $InstallDir 'kura.exe'
    $MainLnk.WorkingDirectory = $InstallDir
    $MainLnk.Description = 'Kura — Native On-Screen Keyboard & Local Voice Dictation'
    if (Test-Path $IconDst) { $MainLnk.IconLocation = "$IconDst,0" }
    $MainLnk.Save()

    $VoiceLnk = $Wsh.CreateShortcut((Join-Path $StartMenuDir 'Kura Voice.lnk'))
    $VoiceLnk.TargetPath = Join-Path $InstallDir 'kura.exe'
    $VoiceLnk.Arguments = '--voice-daemon'
    $VoiceLnk.WorkingDirectory = $InstallDir
    $VoiceLnk.Description = 'Kura Voice — Local AI Dictation Daemon'
    if (Test-Path $IconDst) { $VoiceLnk.IconLocation = "$IconDst,0" }
    $VoiceLnk.Save()

    # Add InstallDir to User PATH
    $UserPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $Entries = @()
    if ($UserPath) { $Entries = $UserPath.Split(';') | Where-Object { $_ -ne '' } }
    if (-not ($Entries | Where-Object { $_.TrimEnd('\') -ieq $InstallDir.TrimEnd('\') })) {
        $NewPath = ($Entries + $InstallDir) -join ';'
        [Environment]::SetEnvironmentVariable('Path', $NewPath, 'User')
    }

    # Register in Windows Installed Apps (Add/Remove Programs)
    $SizeKB = [int]((Get-ChildItem -Path $InstallDir -Recurse -File | Measure-Object -Property Length -Sum).Sum / 1KB)
    New-Item -Path $UninstallReg -Force | Out-Null
    Set-ItemProperty -Path $UninstallReg -Name 'DisplayName' -Value $AppName
    Set-ItemProperty -Path $UninstallReg -Name 'DisplayVersion' -Value $AppVersion
    Set-ItemProperty -Path $UninstallReg -Name 'Publisher' -Value 'CodePlue'
    Set-ItemProperty -Path $UninstallReg -Name 'InstallLocation' -Value $InstallDir
    Set-ItemProperty -Path $UninstallReg -Name 'URLInfoAbout' -Value "https://github.com/$Repo"
    Set-ItemProperty -Path $UninstallReg -Name 'EstimatedSize' -Type DWord -Value $SizeKB
    Set-ItemProperty -Path $UninstallReg -Name 'NoModify' -Type DWord -Value 1
    Set-ItemProperty -Path $UninstallReg -Name 'NoRepair' -Type DWord -Value 1
    if (Test-Path $IconDst) {
        Set-ItemProperty -Path $UninstallReg -Name 'DisplayIcon' -Value $IconDst
    }
    Set-ItemProperty -Path $UninstallReg -Name 'UninstallString' -Value "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$UninstDst`""

    Write-Host ''
    Write-Host "Kura v$AppVersion installed successfully!" -ForegroundColor Green
    Write-Host "  Location: $InstallDir"
    Write-Host "  Config:   $(Join-Path $env:APPDATA 'Kura')"
    Write-Host "  Data:     $(Join-Path $env:LOCALAPPDATA 'Kura')"
    Write-Host "  Search 'Kura' in the Start Menu or run 'kura' in a new terminal."
} finally {
    if ($TempDir -and (Test-Path $TempDir)) {
        Remove-Item -Recurse -Force $TempDir -ErrorAction SilentlyContinue
    }
}
