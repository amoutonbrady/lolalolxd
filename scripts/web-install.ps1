# Downloads the latest lolalolxd Windows release zip from GitHub Releases
# and installs it globally for the current user (no repo clone or compiler needed).
$ErrorActionPreference = "Stop"

$repo = "amoutonbrady/lolalolxd"
$zipName = "lolalolxd-win64.zip"
$apiUrl = "https://api.github.com/repos/$repo/releases/latest"

Write-Host "[lolalolxd] Fetching latest release info..."
$headers = @{ "User-Agent" = "lolalolxd-installer" }
$release = Invoke-RestMethod -Uri $apiUrl -Headers $headers
$asset = $release.assets | Where-Object { $_.name -eq $zipName } | Select-Object -First 1
if (-not $asset) {
    throw "Could not find $zipName in release $($release.tag_name)."
}

$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("lolalolxd-install-" + [guid]::NewGuid().ToString("N"))
$zipPath = Join-Path $tmpRoot $zipName
$extractDir = Join-Path $tmpRoot "pkg"

try {
    New-Item -ItemType Directory -Path $extractDir -Force | Out-Null
    Write-Host "[lolalolxd] Downloading $($release.tag_name) ($zipName)..."
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zipPath -Headers $headers -UseBasicParsing

    Write-Host "[lolalolxd] Extracting..."
    Expand-Archive -Path $zipPath -DestinationPath $extractDir -Force

    Write-Host "[lolalolxd] Installing..."
    & (Join-Path $extractDir "scripts\install.ps1") -SkipBuild
}
finally {
    if (Test-Path $tmpRoot) {
        Remove-Item -Path $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
