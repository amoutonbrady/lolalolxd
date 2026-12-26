# Globally installs lolalolxd for the current Windows user:
#  - Zero-console GUI binary (lolalolxd.exe) + CLI binary (lolalolxd-cli.exe)
#  - Adds install directory to User PATH and broadcasts WM_SETTINGCHANGE
#  - Creates Start Menu & Desktop shortcuts with embedded icon
#  - Registers Windows Apps & Features Uninstall entry
#  - Registers native Windows Scheduled Task for silent automatic updates
param(
    [switch]$SkipBuild,
    [string]$UpdateUrl = "",
    [switch]$NoDesktopShortcut,
    [switch]$NoAutoUpdateTask
)

$ErrorActionPreference = "Stop"

$AppName = "lolalolxd"
$AppId = "lolalolxd"
$Version = "0.5.1"
$Publisher = "lolalolxd"
$TaskName = "lolalolxdAutoUpdate"

$repoRoot = Split-Path -Parent $PSScriptRoot
$distDir = Join-Path $repoRoot "dist"
$installDir = Join-Path $env:LOCALAPPDATA "Programs\$AppId"
$guiDest = Join-Path $installDir "lolalolxd.exe"
$cliDest = Join-Path $installDir "lolalolxd-cli.exe"
$icoDest = Join-Path $installDir "lolalolxd.ico"
$uninstDest = Join-Path $installDir "uninstall.ps1"

if (-not $SkipBuild) {
    & (Join-Path $PSScriptRoot "build-windows.ps1")
}

$guiSrc = Join-Path $distDir "lolalolxd.exe"
$cliSrc = Join-Path $distDir "lolalolxd-cli.exe"
$icoSrc = Join-Path $repoRoot "assets\lolalolxd.ico"
$uninstSrc = Join-Path $PSScriptRoot "uninstall.ps1"

if (-not (Test-Path $guiSrc) -or -not (Test-Path $cliSrc)) {
    throw "Built binaries not found in $distDir. Run without -SkipBuild."
}

# Stop running GUI instance cleanly if present
Get-Process -Name "lolalolxd" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 300

# 1. Copy binaries, icon, and uninstaller
if (-not (Test-Path $installDir)) {
    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
}
Copy-Item -Path $guiSrc -Destination $guiDest -Force
Copy-Item -Path $cliSrc -Destination $cliDest -Force
if (Test-Path $icoSrc) {
    Copy-Item -Path $icoSrc -Destination $icoDest -Force
}
$assetsDest = Join-Path $installDir "assets"
if (-not (Test-Path $assetsDest)) {
    New-Item -ItemType Directory -Path $assetsDest -Force | Out-Null
}
foreach ($pngName in @("lolalolxd-icon.png", "rift-standby-atmosphere.png", "obsidian-filigree-watermark.png")) {
    $srcPng = Join-Path $repoRoot "assets\$pngName"
    if (Test-Path $srcPng) {
        Copy-Item -Path $srcPng -Destination (Join-Path $assetsDest $pngName) -Force
    }
}
$fontsSrc = Join-Path $repoRoot "assets\fonts"
$fontsDest = Join-Path $assetsDest "fonts"
if (Test-Path $fontsSrc) {
    if (-not (Test-Path $fontsDest)) {
        New-Item -ItemType Directory -Path $fontsDest -Force | Out-Null
    }
    Get-ChildItem -Path $fontsSrc -Filter "*.ttf" | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination (Join-Path $fontsDest $_.Name) -Force
    }
}
Copy-Item -Path $uninstSrc -Destination $uninstDest -Force
Write-Output "[install] Installed files to $installDir"

# 2. Add install directory to User PATH (idempotent) + broadcast WM_SETTINGCHANGE
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($null -eq $userPath) { $userPath = "" }
$pathParts = $userPath.Split(";", [System.StringSplitOptions]::RemoveEmptyEntries)
$alreadyInPath = $false
foreach ($p in $pathParts) {
    if ($p.TrimEnd("\").Equals($installDir.TrimEnd("\"), [System.StringComparison]::OrdinalIgnoreCase)) {
        $alreadyInPath = $true
        break
    }
}
if (-not $alreadyInPath) {
    $newPath = if ([string]::IsNullOrWhiteSpace($userPath)) { $installDir } else { "$userPath;$installDir" }
    [Environment]::SetEnvironmentVariable("Path", $newPath, "User")
    Write-Output "[install] Added $installDir to User PATH"
}

$envBroadcastCs = @"
using System;
using System.Runtime.InteropServices;
public static class EnvBroadcast {
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
    public static extern IntPtr SendMessageTimeout(
        IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam,
        uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
    public static void Notify() {
        UIntPtr res;
        SendMessageTimeout(new IntPtr(0xFFFF), 0x001A, UIntPtr.Zero, "Environment", 0x0002, 5000, out res);
    }
}
"@
if (-not ("EnvBroadcast" -as [type])) {
    Add-Type -TypeDefinition $envBroadcastCs -Language CSharp
}
[EnvBroadcast]::Notify()

# 3. Create Start Menu & Desktop shortcuts
$wsh = New-Object -ComObject WScript.Shell

$startMenuDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
$startShortcut = Join-Path $startMenuDir "$AppName.lnk"
$sc = $wsh.CreateShortcut($startShortcut)
$sc.TargetPath = $guiDest
$sc.WorkingDirectory = $installDir
$sc.IconLocation = "$guiDest,0"
$sc.Description = "lolalolxd - Minimal native League of Legends companion"
$sc.Save()
Write-Output "[install] Created Start Menu shortcut: $startShortcut"

if (-not $NoDesktopShortcut) {
    $desktopDir = [Environment]::GetFolderPath("Desktop")
    $deskShortcut = Join-Path $desktopDir "$AppName.lnk"
    $dsc = $wsh.CreateShortcut($deskShortcut)
    $dsc.TargetPath = $guiDest
    $dsc.WorkingDirectory = $installDir
    $dsc.IconLocation = "$guiDest,0"
    $dsc.Description = "lolalolxd - Minimal native League of Legends companion"
    $dsc.Save()
    Write-Output "[install] Created Desktop shortcut: $deskShortcut"
}

# 4. Register Windows Apps & Features Uninstall entry (HKCU, no admin required)
$regPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$AppId"
if (-not (Test-Path $regPath)) {
    New-Item -Path $regPath -Force | Out-Null
}
$totalBytes = (Get-Item $guiDest).Length + (Get-Item $cliDest).Length
$estKb = [int][Math]::Ceiling($totalBytes / 1024.0)
$uninstCmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$uninstDest`""

Set-ItemProperty -Path $regPath -Name "DisplayName" -Value $AppName
Set-ItemProperty -Path $regPath -Name "DisplayVersion" -Value $Version
Set-ItemProperty -Path $regPath -Name "Publisher" -Value $Publisher
Set-ItemProperty -Path $regPath -Name "DisplayIcon" -Value "$guiDest,0"
Set-ItemProperty -Path $regPath -Name "InstallLocation" -Value $installDir
Set-ItemProperty -Path $regPath -Name "UninstallString" -Value $uninstCmd
Set-ItemProperty -Path $regPath -Name "QuietUninstallString" -Value $uninstCmd
Set-ItemProperty -Path $regPath -Name "EstimatedSize" -Value $estKb -Type DWord
Set-ItemProperty -Path $regPath -Name "NoModify" -Value 1 -Type DWord
Set-ItemProperty -Path $regPath -Name "NoRepair" -Value 1 -Type DWord
Write-Output "[install] Registered Apps & Features entry: $regPath"

# 5. Register native Windows Scheduled Task for automatic updates
if (-not $NoAutoUpdateTask) {
    try {
        $action = New-ScheduledTaskAction -Execute $guiDest -Argument "--update --silent" -WorkingDirectory $installDir
        $tLogon = New-ScheduledTaskTrigger -AtLogOn
        $tLogon.Delay = "PT2M"
        $tDaily = New-ScheduledTaskTrigger -Daily -At "12:00PM"
        $settings = New-ScheduledTaskSettingsSet `
            -AllowStartIfOnBatteries `
            -DontStopIfGoingOnBatteries `
            -StartWhenAvailable `
            -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
        Register-ScheduledTask `
            -TaskName $TaskName `
            -Action $action `
            -Trigger @($tLogon, $tDaily) `
            -Settings $settings `
            -Description "Automatically checks and installs signed HTTPS updates for lolalolxd." `
            -Force | Out-Null
        Write-Output "[install] Registered Scheduled Task: $TaskName"
    }
    catch {
        Write-Warning "Register-ScheduledTask failed ($_); falling back to schtasks.exe"
        & schtasks.exe /Create /TN $TaskName /TR "`"$guiDest`" --update --silent" /SC DAILY /ST 12:00 /F | Out-Null
    }
}

# 6. Configure optional HTTPS update feed URL
if (-not [string]::IsNullOrWhiteSpace($UpdateUrl)) {
    & $cliDest --set-update-url $UpdateUrl
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to configure update URL: $UpdateUrl"
    }
}

Write-Output ""
Write-Output "=== $AppName v$Version installed globally ==="
Write-Output "GUI: $guiDest"
Write-Output "CLI: $cliDest (open a new terminal to use 'lolalolxd-cli.exe' directly)"
Write-Output "Auto-Update Task: $TaskName"
if ([string]::IsNullOrWhiteSpace($UpdateUrl)) {
    Write-Output "Tip: Configure an HTTPS update feed anytime with:"
    Write-Output "  lolalolxd-cli.exe --set-update-url https://your-host/manifest.json"
}
