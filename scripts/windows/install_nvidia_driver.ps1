# Install or update the NVIDIA driver on Windows in one step, for the card this PC has.
#
# Run in PowerShell as administrator (Win+X, "Terminal (Admin)"), from a clone:
#   powershell -ExecutionPolicy Bypass -File scripts\windows\install_nvidia_driver.ps1
# or straight from the repository (options go after the closing parenthesis):
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/cepera/dub-anything/main/scripts/windows/install_nvidia_driver.ps1)))
#
# It finds the NVIDIA GPU by its PCI vendor id (this works before any NVIDIA driver is
# installed), downloads TinyNvidiaUpdateChecker (GPL-3.0,
# https://github.com/HawaiiBeach/TinyNvidiaUpdateChecker; a pinned release, checked by
# its SHA-256) and the .NET 10 Desktop Runtime it needs if missing, and lets it look the
# card up on NVIDIA's own driver service (desktop or notebook, GeForce or RTX/Quadro) and
# run NVIDIA's installer silently (/s /noreboot). Then it checks with nvidia-smi.
# Everything it does goes to %TEMP%\dub-anything-nvidia\install.log.
# WSL2 uses this Windows driver; never install a Linux NVIDIA driver inside WSL.
#
# Options: -Studio for the Studio driver instead of Game Ready, -Force to reinstall even
# when the driver is new enough, -MinVersion 570 for the version Dub Anything's CUDA 12.8
# PyTorch needs, -DryRun to find the card and the driver without downloading it.

param(
    [switch]$Studio,
    [switch]$Force,
    [switch]$DryRun,
    [int]$MinVersion = 570
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"  # Invoke-WebRequest is many times faster without its progress bar
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$TnucVersion = "1.30.0"
$TnucUrl = "https://github.com/HawaiiBeach/TinyNvidiaUpdateChecker/releases/download/v$TnucVersion/TinyNvidiaUpdateChecker.exe"
$TnucSha256 = "63C28FDE4D8C6D2FCB1C26585D81367975457C8417974267BC204297A4C5BCAE"
$DotnetUrl = "https://aka.ms/dotnet/10.0/windowsdesktop-runtime-win-x64.exe"

$work = Join-Path $env:TEMP "dub-anything-nvidia"
New-Item -ItemType Directory -Force -Path $work | Out-Null
$log = Join-Path $work "install.log"

function Say($text) { Write-Host "==> $text" -ForegroundColor Cyan }
# Throw rather than exit: run from a downloaded script block, exit would close the window.
function Fail($text) {
    Write-Host "ERROR: $text" -ForegroundColor Red
    Write-Host "Log: $log" -ForegroundColor Yellow
    try { Stop-Transcript | Out-Null } catch {}
    throw $text
}

function Get-DriverVersion {
    # nvidia-smi ships with the driver; without a driver it is missing or fails.
    $smi = Join-Path $env:SystemRoot "System32\nvidia-smi.exe"
    if (-not (Test-Path $smi)) { return $null }
    $out = & $smi --query-gpu=name,driver_version --format=csv,noheader 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $out) { return $null }
    $parts = ($out | Select-Object -First 1).ToString().Split(",")
    return [pscustomobject]@{ Name = $parts[0].Trim(); Version = $parts[1].Trim() }
}

function Watch-Install($proc) {
    # The tool's own console output stays visible; on top of it, a progress bar says
    # which stage runs, and every 30 s a line goes to the screen and the log, so a long
    # download or a silent install never looks like a hang. The tool downloads into
    # %TEMP%\<version>\ (".part" until complete); NVIDIA's setup then unpacks into
    # C:\NVIDIA\DisplayDriver and runs from there.
    $start = Get-Date
    $lastBeat = $start
    $dlStart = $null
    while (-not $proc.HasExited) {
        Start-Sleep -Seconds 2
        $now = Get-Date
        $elapsed = "{0:mm\:ss}" -f ($now - $start)
        $file = Get-ChildItem -Path $env:TEMP -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^\d{3}\.\d{2}$' } |
            ForEach-Object { Get-ChildItem -Path $_.FullName -File -ErrorAction SilentlyContinue } |
            Where-Object { $_.LastWriteTime -ge $start.AddMinutes(-1) -and $_.Name -match '\.exe(\.part)?$' } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        $setup = Get-Process -ErrorAction SilentlyContinue | Where-Object {
            try { $_.Path -like "C:\NVIDIA\*" -or ($file -and $_.Path -eq $file.FullName) } catch { $false } }
        if ($setup) {
            $stage = "Installing the driver (NVIDIA setup runs silently; the screen may go dark for a moment)"
            $status = "elapsed $elapsed"
            $pct = -1
        } elseif ($file) {
            # A file still being written reports a stale size in directory listings: read
            # the length from an open handle that shares the file with the writer.
            $bytes = try {
                $fs = [IO.File]::Open($file.FullName, "Open", "Read", "ReadWrite, Delete")
                try { $fs.Length } finally { $fs.Dispose() }
            } catch { $file.Length }
            if (-not $dlStart) { $dlStart = $file.CreationTime }
            $secs = [math]::Max(1, ($now - $dlStart).TotalSeconds)
            $speed = $bytes / 1MB / $secs  # average since the download began
            $mb = [int]($bytes / 1MB)
            $done = $file.Name -notlike "*.part"
            $stage = if ($done) { "Download complete, starting the installer" } else { "Downloading the driver" }
            # Notebook and desktop packages run 700-900 MB: the bar assumes 850.
            $status = "$mb MB, {0:N1} MB/s, elapsed $elapsed" -f $speed
            $pct = if ($done) { 100 } else { [math]::Min(99, [int]($mb * 100 / 850)) }
        } else {
            $stage = "Looking up the driver for this card"
            $status = "elapsed $elapsed"
            $pct = -1
        }
        Write-Progress -Activity "NVIDIA driver" -Status "$stage - $status" -PercentComplete $pct
        if (($now - $lastBeat).TotalSeconds -ge 30) {
            Write-Host "    ... $stage - $status"
            $lastBeat = $now
        }
    }
    Write-Progress -Activity "NVIDIA driver" -Completed
}

function Test-DesktopRuntime10 {
    $dir = Join-Path $env:ProgramFiles "dotnet\shared\Microsoft.WindowsDesktop.App"
    return [bool](Get-ChildItem -Path $dir -Directory -Filter "10.*" -ErrorAction SilentlyContinue)
}

Start-Transcript -Path $log -Append | Out-Null
try {
    Say "Windows $([Environment]::OSVersion.Version), PowerShell $($PSVersionTable.PSVersion)"

    # 1. Administrator: NVIDIA's installer needs it, and a hidden UAC prompt would stall it.
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $admin -and -not $DryRun) { Fail "Run this in PowerShell as administrator (Win+X, 'Terminal (Admin)')." }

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
        if (-not $Force -and -not $DryRun -and [double]$current.Version -ge $MinVersion) {
            Say "Driver $($current.Version) >= ${MinVersion}: nothing to do (use -Force to reinstall the latest)."
            return
        }
    } else {
        Say "No working NVIDIA driver yet (nvidia-smi missing or failing)."
    }

    # 4. The .NET 10 Desktop Runtime that TinyNvidiaUpdateChecker runs on.
    if (Test-DesktopRuntime10) {
        Say ".NET 10 Desktop Runtime: present"
    } else {
        Say "Installing the .NET 10 Desktop Runtime (about 60 MB)"
        $dotnet = Join-Path $work "windowsdesktop-runtime-10-win-x64.exe"
        Invoke-WebRequest -Uri $DotnetUrl -OutFile $dotnet -UseBasicParsing
        $sig = Get-AuthenticodeSignature $dotnet
        if ($sig.Status -ne "Valid" -or $sig.SignerCertificate.Subject -notmatch "Microsoft") {
            Fail "The .NET installer's signature is not a valid Microsoft one ($($sig.Status))."
        }
        $p = Start-Process -FilePath $dotnet -ArgumentList "/install", "/quiet", "/norestart" -Wait -PassThru
        Say ".NET installer finished with code $($p.ExitCode)"
        # 0 is done, 3010 is done but wants a reboot, 1638 is a newer version already there
        if ($p.ExitCode -notin 0, 3010, 1638 -or -not (Test-DesktopRuntime10)) {
            Fail ".NET 10 Desktop Runtime did not install (code $($p.ExitCode))."
        }
    }

    # 5. TinyNvidiaUpdateChecker itself: a pinned release, checked before it runs.
    $tnuc = Join-Path $work "TinyNvidiaUpdateChecker.exe"
    if (-not (Test-Path $tnuc) -or (Get-FileHash $tnuc -Algorithm SHA256).Hash -ne $TnucSha256) {
        Say "Downloading TinyNvidiaUpdateChecker $TnucVersion"
        Invoke-WebRequest -Uri $TnucUrl -OutFile $tnuc -UseBasicParsing
    }
    $hash = (Get-FileHash $tnuc -Algorithm SHA256).Hash
    if ($hash -ne $TnucSha256) { Fail "TinyNvidiaUpdateChecker's SHA-256 is $hash, expected $TnucSha256." }
    Unblock-File -Path $tnuc

    # 6. Its settings, written in advance: otherwise its first run asks three questions.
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

    # 7. Find (and unless -DryRun, download and install) the recommended driver.
    if ($DryRun) {
        $tnucArgs = @("--config-override=`"$config`"", "--dry-run", "--noprompt")
        Say "Looking up the driver for this card (dry run: nothing is downloaded)"
    } else {
        $tnucArgs = @("--config-override=`"$config`"", "--confirm-dl", "--noprompt")
        if ($Force) { $tnucArgs += "--force-dl" }
        Say "Downloading and installing the NVIDIA driver (about 700-900 MB; the screen may go dark for a moment)"
    }
    $p = Start-Process -FilePath $tnuc -ArgumentList $tnucArgs -PassThru -NoNewWindow
    $null = $p.Handle  # keeps the exit code readable after the process ends
    Watch-Install $p
    $p.WaitForExit()
    Say "TinyNvidiaUpdateChecker finished with code $($p.ExitCode)"
    if ($DryRun) { return }

    # 8. Check. A fresh install often needs the reboot before nvidia-smi answers.
    Start-Sleep -Seconds 5
    $after = Get-DriverVersion
    if ($after -and [double]$after.Version -ge $MinVersion) {
        Say "OK: driver $($after.Version) on $($after.Name)."
        Say "Reboot Windows now; WSL starts afresh with it. Then open Ubuntu and run nvidia-smi."
        Say "(Without a reboot, run wsl --shutdown instead: a WSL that was running keeps the old driver until it restarts.)"
        return
    }
    $installed = Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceID -like "PCI\VEN_10DE&DEV_*" -and $_.DeviceClass -eq "DISPLAY" } |
        Select-Object -First 1
    if ($installed) { Say "Windows lists NVIDIA driver $($installed.DriverVersion) for $($installed.DeviceName)." }
    if ($p.ExitCode -eq 0) {
        Say "The installer finished but nvidia-smi doesn't answer yet: reboot, then run this again to check (it does nothing if all is well)."
        return
    }
    Fail "The driver did not install (code $($p.ExitCode)). Reboot and run this again; if it fails twice, install the driver from https://www.nvidia.com/drivers, the NVIDIA App, or the laptop maker's support page, and send $log."
}
finally {
    try { Stop-Transcript | Out-Null } catch {}
}
