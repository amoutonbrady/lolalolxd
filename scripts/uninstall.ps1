# Cleanly uninstalls lolalolxd from the current Windows user.
$ErrorActionPreference = "Continue"

$AppName = "lolalolxd"
$AppId = "lolalolxd"
$TaskName = "lolalolxdAutoUpdate"
$installDir = Join-Path $env:LOCALAPPDATA "Programs\$AppId"
$regPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$AppId"
$startShortcut = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\$AppName.lnk"
$deskShortcut = Join-Path ([Environment]::GetFolderPath("Desktop")) "$AppName.lnk"

# 1. Stop running processes
Get-Process -Name "lolalolxd" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 300

# 2. Remove Scheduled Task
if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Output "[uninstall] Removed Scheduled Task: $TaskName"
}

# 3. Remove Apps & Features registry key
if (Test-Path $regPath) {
    Remove-Item -Path $regPath -Force -ErrorAction SilentlyContinue
    Write-Output "[uninstall] Removed registry entry: $regPath"
}

# 4. Remove shortcuts
if (Test-Path $startShortcut) {
    Remove-Item -Path $startShortcut -Force -ErrorAction SilentlyContinue
    Write-Output "[uninstall] Removed Start Menu shortcut"
}
if (Test-Path $deskShortcut) {
    Remove-Item -Path $deskShortcut -Force -ErrorAction SilentlyContinue
    Write-Output "[uninstall] Removed Desktop shortcut"
}

# 5. Remove install directory from User PATH
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (-not [string]::IsNullOrWhiteSpace($userPath)) {
    $filtered = @()
    foreach ($p in $userPath.Split(";", [System.StringSplitOptions]::RemoveEmptyEntries)) {
        if (-not $p.TrimEnd("\").Equals($installDir.TrimEnd("\"), [System.StringComparison]::OrdinalIgnoreCase)) {
            $filtered += $p
        }
    }
    [Environment]::SetEnvironmentVariable("Path", ($filtered -join ";"), "User")
    Write-Output "[uninstall] Removed $installDir from User PATH"
}

# 6. Broadcast WM_SETTINGCHANGE
$envBroadcastCs = @"
using System;
using System.Runtime.InteropServices;
public static class EnvBroadcastUninstall {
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
if (-not ("EnvBroadcastUninstall" -as [type])) {
    Add-Type -TypeDefinition $envBroadcastCs -Language CSharp
}
[EnvBroadcastUninstall]::Notify()

# 7. Delete install directory
if (Test-Path $installDir) {
    Remove-Item -Path $installDir -Recurse -Force -ErrorAction SilentlyContinue
    Write-Output "[uninstall] Deleted $installDir"
}

Write-Output "$AppName has been uninstalled."
