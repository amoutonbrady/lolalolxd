# Builds release Windows binaries (GUI + CLI) with embedded Hextech Blood Crest icon,
# Win32 VERSIONINFO, preserved RT_MANIFEST, and PE checksums.
param(
    [switch]$RegenerateIcon
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$env:PATH = "C:\Users\amout\AppData\Local\Programs\Blood\bin;C:\Program Files\LLVM\bin;C:\Program Files\Git\cmd;" + $env:PATH

$distDir = Join-Path $repoRoot "dist"
$assetsDir = Join-Path $repoRoot "assets"
$icoPath = Join-Path $assetsDir "lolalolxd.ico"
$rcPath = Join-Path $assetsDir "app.rc"
$resPath = Join-Path $distDir "app.res"
$cliExe = Join-Path $distDir "lolalolxd-cli.exe"
$guiExe = Join-Path $distDir "lolalolxd.exe"

if (-not (Test-Path $distDir)) {
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null
}

# 1. Generate multi-resolution icon if missing or requested
if ($RegenerateIcon -or -not (Test-Path $icoPath)) {
    & (Join-Path $PSScriptRoot "generate-icon.ps1")
}

# 2. Build optimized release binary via Blood compiler
Push-Location $repoRoot
try {
    Write-Output "[build] Compiling release binary with blood build --release..."
    & blood build --release -o $cliExe
    if ($LASTEXITCODE -ne 0) {
        throw "blood build --release failed with exit code $LASTEXITCODE"
    }
}
finally {
    Pop-Location
}

# 3. Compile Win32 resources (ICON + VERSIONINFO) with llvm-rc
Write-Output "[build] Compiling resources with llvm-rc..."
Push-Location $assetsDir
try {
    & llvm-rc /FO $resPath $rcPath
    if ($LASTEXITCODE -ne 0) {
        throw "llvm-rc failed with exit code $LASTEXITCODE"
    }
}
finally {
    Pop-Location
}

# 4. Inject ICON, GROUP_ICON, and VERSIONINFO into PE while preserving RT_MANIFEST,
#    then produce GUI-subsystem lolalolxd.exe and recompute PE CheckSums.
$helperCs = @"
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

public static class PePackager {
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern IntPtr BeginUpdateResourceW(string pFileName, bool bDeleteExistingResources);

    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern bool UpdateResourceW(
        IntPtr hUpdate, IntPtr lpType, IntPtr lpName, ushort wLanguage, byte[] lpData, uint cbData);

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool EndUpdateResourceW(IntPtr hUpdate, bool fDiscard);

    [DllImport("imagehlp.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern uint MapFileAndCheckSumW(string Filename, out uint HeaderSum, out uint CheckSum);

    private static int Align4(int n) {
        return (n + 3) & ~3;
    }

    private static IntPtr ReadResId(byte[] buf, ref int pos, out string strName) {
        strName = null;
        ushort first = BitConverter.ToUInt16(buf, pos);
        if (first == 0xFFFF) {
            ushort id = BitConverter.ToUInt16(buf, pos + 2);
            pos += 4;
            return new IntPtr(id);
        }
        int start = pos;
        while (pos + 1 < buf.Length && BitConverter.ToUInt16(buf, pos) != 0) {
            pos += 2;
        }
        strName = Encoding.Unicode.GetString(buf, start, pos - start);
        pos += 2;
        return IntPtr.Zero;
    }

    public static int InjectResFile(string exePath, string resPath) {
        byte[] res = File.ReadAllBytes(resPath);
        IntPtr h = BeginUpdateResourceW(exePath, false);
        if (h == IntPtr.Zero) {
            throw new InvalidOperationException("BeginUpdateResourceW failed: " + Marshal.GetLastWin32Error());
        }
        int count = 0;
        bool committed = false;
        try {
            int pos = 0;
            while (pos + 8 <= res.Length) {
                uint dataSize = BitConverter.ToUInt32(res, pos);
                uint headerSize = BitConverter.ToUInt32(res, pos + 4);
                int headerStart = pos;
                int idPos = pos + 8;

                string typeStr;
                IntPtr typeId = ReadResId(res, ref idPos, out typeStr);
                string nameStr;
                IntPtr nameId = ReadResId(res, ref idPos, out nameStr);
                idPos = Align4(idPos);

                // Fixed trailer after TYPE and NAME: DataVersion(4), MemoryFlags(2), LanguageId(2), Version(4), Characteristics(4)
                ushort langId = BitConverter.ToUInt16(res, idPos + 6);
                int dataStart = headerStart + (int)headerSize;
                int nextPos = Align4(dataStart + (int)dataSize);

                if (dataSize > 0) {
                    byte[] payload = new byte[dataSize];
                    Buffer.BlockCopy(res, dataStart, payload, 0, (int)dataSize);
                    IntPtr pType = typeId;
                    IntPtr pName = nameId;
                    bool allocType = false;
                    bool allocName = false;
                    try {
                        if (typeStr != null) { pType = Marshal.StringToHGlobalUni(typeStr); allocType = true; }
                        if (nameStr != null) { pName = Marshal.StringToHGlobalUni(nameStr); allocName = true; }
                        if (!UpdateResourceW(h, pType, pName, langId, payload, dataSize)) {
                            throw new InvalidOperationException("UpdateResourceW failed: " + Marshal.GetLastWin32Error());
                        }
                        count++;
                    }
                    finally {
                        if (allocType) Marshal.FreeHGlobal(pType);
                        if (allocName) Marshal.FreeHGlobal(pName);
                    }
                }
                pos = nextPos;
            }
            if (!EndUpdateResourceW(h, false)) {
                throw new InvalidOperationException("EndUpdateResourceW failed: " + Marshal.GetLastWin32Error());
            }
            committed = true;
        }
        finally {
            if (!committed) EndUpdateResourceW(h, true);
        }
        return count;
    }

    public static void PatchSubsystem(string exePath, ushort subsystem) {
        byte[] data = File.ReadAllBytes(exePath);
        if (data.Length < 64 || data[0] != 0x4D || data[1] != 0x5A) {
            throw new InvalidOperationException("Invalid PE header (missing MZ)");
        }
        int peOff = BitConverter.ToInt32(data, 0x3C);
        if (peOff + 24 + 70 > data.Length ||
            data[peOff] != 0x50 || data[peOff + 1] != 0x45 || data[peOff + 2] != 0 || data[peOff + 3] != 0) {
            throw new InvalidOperationException("Invalid PE signature");
        }
        ushort magic = BitConverter.ToUInt16(data, peOff + 24);
        if (magic != 0x020B) {
            throw new InvalidOperationException("Expected PE32+ executable");
        }
        byte[] subBytes = BitConverter.GetBytes(subsystem);
        data[peOff + 24 + 68] = subBytes[0];
        data[peOff + 24 + 69] = subBytes[1];
        File.WriteAllBytes(exePath, data);
    }

    public static void FixCheckSum(string exePath) {
        uint headerSum;
        uint checkSum;
        uint rc = MapFileAndCheckSumW(exePath, out headerSum, out checkSum);
        if (rc != 0) {
            throw new InvalidOperationException("MapFileAndCheckSumW failed with code " + rc);
        }
        byte[] data = File.ReadAllBytes(exePath);
        int peOff = BitConverter.ToInt32(data, 0x3C);
        int sumOff = peOff + 24 + 64;
        byte[] sumBytes = BitConverter.GetBytes(checkSum);
        Buffer.BlockCopy(sumBytes, 0, data, sumOff, 4);
        File.WriteAllBytes(exePath, data);
    }
}
"@

if (-not ("PePackager" -as [type])) {
    Add-Type -TypeDefinition $helperCs -Language CSharp
}

Write-Output "[build] Injecting icon & VERSIONINFO into lolalolxd-cli.exe (preserving RT_MANIFEST)..."
$injected = [PePackager]::InjectResFile($cliExe, $resPath)
[PePackager]::FixCheckSum($cliExe)
Write-Output "[build] Injected $injected resource record(s)."

Write-Output "[build] Creating GUI-subsystem binary lolalolxd.exe..."
Copy-Item -Path $cliExe -Destination $guiExe -Force
[PePackager]::PatchSubsystem($guiExe, [uint16]2)
[PePackager]::FixCheckSum($guiExe)

# 5. Generate SHA256SUMS.txt and manifest.json using version from package.blood
$pkgText = Get-Content -Path (Join-Path $repoRoot "package.blood") -Raw
$versionMatch = [regex]::Match($pkgText, 'version:\s*"([^"]+)"')
$appVersion = if ($versionMatch.Success) { $versionMatch.Groups[1].Value } else { "0.0.0" }
$cliHash = (Get-FileHash -Path $cliExe -Algorithm SHA256).Hash.ToLower()
$guiHash = (Get-FileHash -Path $guiExe -Algorithm SHA256).Hash.ToLower()
$sumsText = "$guiHash  lolalolxd.exe`n$cliHash  lolalolxd-cli.exe`n"
[System.IO.File]::WriteAllText((Join-Path $distDir "SHA256SUMS.txt"), $sumsText, [System.Text.Encoding]::ASCII)

$manifestJson = "{`n  `"version`": `"$appVersion`",`n  `"url`": `"https://github.com/amoutonbrady/lolalolxd/releases/download/v$appVersion/lolalolxd.exe`",`n  `"sha256`": `"$guiHash`",`n  `"notes`": `"lolalolxd v$appVersion`"`n}`n"
[System.IO.File]::WriteAllText((Join-Path $distDir "manifest.json"), $manifestJson, [System.Text.Encoding]::ASCII)

Write-Output "[build] Done:"
Write-Output "  GUI: $guiExe ($((Get-Item $guiExe).Length) bytes, sha256=$guiHash)"
Write-Output "  CLI: $cliExe ($((Get-Item $cliExe).Length) bytes, sha256=$cliHash)"
