# Install or update the NVIDIA driver on Windows in one step, for the card this PC has.
#
# Run in PowerShell as administrator (Win+X, "Terminal (Admin)"):
#   powershell -ExecutionPolicy Bypass -File scripts\windows\install_nvidia_driver.ps1
# or straight from the repository (add options after the closing parenthesis):
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/cepera/dub-anything/main/scripts/windows/install_nvidia_driver.ps1)))
#
# It finds the NVIDIA GPU by its PCI vendor id (this works before any NVIDIA driver is
# installed), installs TinyNvidiaUpdateChecker with winget (GPL-3.0,
# https://github.com/HawaiiBeach/TinyNvidiaUpdateChecker; it looks the card up on
# NVIDIA's own driver service, desktop or notebook, and runs NVIDIA's installer with
# /s /noreboot), and checks the result with nvidia-smi. WSL2 uses this Windows driver;
# never install a Linux NVIDIA driver inside WSL.
#
# Options (with -File): -Studio for the Studio driver instead of Game Ready, -Force to
# reinstall even when the driver is new enough, -MinVersion 570 for the version Dub
# Anything's CUDA 12.8 PyTorch needs.

param(
    [switch]$Studio,
    [switch]$Force,
    [int]$MinVersion = 570
)

$ErrorActionPreference = "Stop"

function Say($text) { Write-Host "==> $text" -ForegroundColor Cyan }
# Throw rather than exit: run from a downloaded script block, exit would close the window.
function Fail($text) { Write-Host "ERROR: $text" -ForegroundColor Red; throw $text }

function Get-DriverVersion {
    # nvidia-smi ships with the driver; without a driver it is missing or fails.
    $smi = Join-Path $env:SystemRoot "System32\nvidia-smi.exe"
    if (-not (Test-Path $smi)) { return $null }
    $out = & $smi --query-gpu=name,driver_version --format=csv,noheader 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $out) { return $null }
    $line = ($out | Select-Object -First 1).ToString()
    $parts = $line.Split(",")
    return [pscustomobject]@{ Name = $parts[0].Trim(); Version = $parts[1].Trim() }
}

# 1. Administrator: NVIDIA's installer needs it, and a hidden UAC prompt would stall it.
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { Fail "Run this in PowerShell as administrator (Win+X, 'Terminal (Admin)')." }

# 2. Is there an NVIDIA GPU? Vendor 10DE, whether or not a driver is installed.
$gpus = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.DeviceID -like "PCI\VEN_10DE&DEV_*" -and $_.PNPClass -eq "Display" })
if ($gpus.Count -eq 0) {
    $all = (Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ", "
    Fail "No NVIDIA GPU found (display adapters: $all). Dub Anything needs NVIDIA on Windows/WSL; see docs/cloud/README.md."
}
foreach ($g in $gpus) {
    $dev = ($g.DeviceID -split "&DEV_")[1].Substring(0, 4)
    Say "NVIDIA GPU: $($g.Name) (PCI device 10DE:$dev, status $($g.Status))"
}

# 3. Already fine?
$current = Get-DriverVersion
if ($current) {
    Say "Installed driver: $($current.Version) on $($current.Name)"
    if (-not $Force -and [double]$current.Version -ge $MinVersion) {
        Say "Driver $($current.Version) >= ${MinVersion}: nothing to do (use -Force to reinstall the latest)."
        return
    }
} else {
    Say "No working NVIDIA driver yet."
}

# 4. winget (App Installer) installs the tool and its .NET runtime.
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Fail "winget is missing: install 'App Installer' from the Microsoft Store (https://aka.ms/getwinget), then run this again."
}
Say "Installing TinyNvidiaUpdateChecker and the .NET 10 Desktop Runtime with winget"
winget install -e --id Microsoft.DotNet.DesktopRuntime.10 --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Host
winget install -e --id Hawaii_Beach.TinyNvidiaUpdateChecker --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Host

$tnuc = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\TinyNvidiaUpdateChecker.exe"
if (-not (Test-Path $tnuc)) {
    $tnuc = Get-ChildItem -Path (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"), "$env:ProgramFiles\WinGet\Packages" `
        -Recurse -Filter TinyNvidiaUpdateChecker.exe -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $tnuc) { Fail "TinyNvidiaUpdateChecker.exe was not found after winget installed it." }

# 5. Its settings, written in advance: otherwise its first run asks three questions.
$work = Join-Path $env:TEMP "dub-anything-nvidia"
New-Item -ItemType Directory -Force -Path $work | Out-Null
$config = Join-Path $work "app.config"
$type = if ($Studio) { "sd" } else { "grd" }
@"
<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <appSettings>
    <add key="Check for Updates" value="false" />
    <add key="Minimal install" value="false" />
    <add key="Driver type" value="$type" />
  </appSettings>
</configuration>
"@ | Set-Content -Encoding UTF8 -Path $config

# 6. Download and install the recommended driver for this card, silently.
$tnucArgs = @("--config-override=`"$config`"", "--quiet", "--confirm-dl", "--noprompt")
if ($Force) { $tnucArgs += "--force-dl" }
Say "Downloading and installing the NVIDIA driver (several hundred MB; the screen may flicker)"
$p = Start-Process -FilePath $tnuc -ArgumentList $tnucArgs -Wait -PassThru
Say "TinyNvidiaUpdateChecker finished with code $($p.ExitCode)"

# 7. Check.
Start-Sleep -Seconds 5
$after = Get-DriverVersion
if ($after -and [double]$after.Version -ge $MinVersion) {
    Say "OK: driver $($after.Version) on $($after.Name)."
    Say "Reboot Windows now, then in PowerShell run: wsl --shutdown   (WSL picks up the new driver on its next start)"
    return
}
if ($after) {
    Fail "The driver is $($after.Version), older than $MinVersion. Reboot and run this again with -Force, or install the latest driver from https://www.nvidia.com/drivers (or the NVIDIA App)."
}
Fail "nvidia-smi still doesn't work. Reboot and run this again; if it fails twice, install the driver from https://www.nvidia.com/drivers, the NVIDIA App, or the laptop maker's support page."
