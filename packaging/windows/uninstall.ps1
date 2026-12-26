#Requires -Version 5.1
param(
    [switch]$Purge
)
$ErrorActionPreference = 'Stop'

$InstallDir = Join-Path $env:LOCALAPPDATA 'Programs\Kura'
$StartMenuDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
$UninstallReg = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Kura'

Get-Process -Name 'kura' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 200

Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $StartMenuDir 'Kura.lnk')
Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $StartMenuDir 'Kura Voice.lnk')
Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $UninstallReg

# Remove from User PATH
$UserPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($UserPath) {
    $Filtered = $UserPath.Split(';') | Where-Object { $_ -ne '' -and $_.TrimEnd('\') -ine $InstallDir.TrimEnd('\') }
    [Environment]::SetEnvironmentVariable('Path', ($Filtered -join ';'), 'User')
}

if (Test-Path $InstallDir) {
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $InstallDir
}

if ($Purge) {
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue (Join-Path $env:APPDATA 'Kura')
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue (Join-Path $env:LOCALAPPDATA 'Kura')
    Write-Host 'Kura and all user data removed.'
} else {
    Write-Host 'Kura uninstalled. User settings and models were kept in:'
    Write-Host "  $(Join-Path $env:APPDATA 'Kura')"
    Write-Host "  $(Join-Path $env:LOCALAPPDATA 'Kura')"
    Write-Host '(Re-run with -Purge to delete user data.)'
}
