# Generates multi-resolution lolalolxd icon (.ico + 256px .png)
# directly from assets/lolalolxd-icon.png with a crisp rounded-squircle alpha mask.
param(
    [string]$OutIco = "",
    [string]$OutPng = ""
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$repoRoot = Split-Path -Parent $PSScriptRoot
$assetsDir = Join-Path $repoRoot "assets"
$srcCrest = Join-Path $assetsDir "lolalolxd-icon.png"
if (-not (Test-Path $srcCrest)) {
    throw "Missing source crest image: $srcCrest"
}
if ([string]::IsNullOrWhiteSpace($OutIco)) {
    $OutIco = Join-Path $assetsDir "lolalolxd.ico"
}
if ([string]::IsNullOrWhiteSpace($OutPng)) {
    $OutPng = Join-Path $assetsDir "lolalolxd-256.png"
}

function New-RoundedRectPath {
    param([float]$X, [float]$Y, [float]$W, [float]$H, [float]$R)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $R * 2.0
    $path.AddArc($X, $Y, $d, $d, 180, 90)
    $path.AddArc($X + $W - $d, $Y, $d, $d, 270, 90)
    $path.AddArc($X + $W - $d, $Y + $H - $d, $d, $d, 0, 90)
    $path.AddArc($X, $Y + $H - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

$sourceImg = [System.Drawing.Image]::FromFile($srcCrest)
try {
    $sizes = @(16, 24, 32, 48, 64, 128, 256)
    $images = @()
    foreach ($sz in $sizes) {
        $bmp = New-Object System.Drawing.Bitmap($sz, $sz, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try {
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.Clear([System.Drawing.Color]::Transparent)

            $s = [float]$sz
            $pad = [Math]::Max(0.5, $s * 0.03)
            $box = $s - ($pad * 2.0)
            $rad = $s * 0.22
            $clipPath = New-RoundedRectPath -X $pad -Y $pad -W $box -H $box -R $rad
            $g.SetClip($clipPath)

            # Slight zoom crop so the forged gold diamond fills the icon boldly at 16px-32px
            $crop = [float]($sourceImg.Width * 0.06)
            $cropW = [float]($sourceImg.Width - $crop * 2.0)
            $srcRect = New-Object System.Drawing.RectangleF($crop, $crop, $cropW, $cropW)
            $dstRect = New-Object System.Drawing.RectangleF($pad, $pad, $box, $box)
            $g.DrawImage($sourceImg, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)

            $g.ResetClip()
            $rimW = [Math]::Max(1.0, $s * 0.025)
            $rimPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(145, 201, 164, 92), $rimW)
            $g.DrawPath($rimPen, $clipPath)
            $rimPen.Dispose()
            $clipPath.Dispose()

            $ms = New-Object System.IO.MemoryStream
            $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
            $bytes = $ms.ToArray()
            $ms.Dispose()

            $images += [pscustomobject]@{ Size = $sz; Bytes = $bytes }
            if ($sz -eq 256) {
                [System.IO.File]::WriteAllBytes($OutPng, $bytes)
            }
        }
        finally {
            $g.Dispose()
            $bmp.Dispose()
        }
    }

    $icoMs = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter($icoMs)
    try {
        $bw.Write([uint16]0)
        $bw.Write([uint16]1)
        $bw.Write([uint16]$images.Count)
        $offset = 6 + (16 * $images.Count)
        foreach ($img in $images) {
            $dim = if ($img.Size -ge 256) { [byte]0 } else { [byte]$img.Size }
            $bw.Write($dim)
            $bw.Write($dim)
            $bw.Write([byte]0)
            $bw.Write([byte]0)
            $bw.Write([uint16]1)
            $bw.Write([uint16]32)
            $bw.Write([uint32]$img.Bytes.Length)
            $bw.Write([uint32]$offset)
            $offset += $img.Bytes.Length
        }
        foreach ($img in $images) {
            $bw.Write($img.Bytes)
        }
        $bw.Flush()
        [System.IO.File]::WriteAllBytes($OutIco, $icoMs.ToArray())
    }
    finally {
        $bw.Dispose()
        $icoMs.Dispose()
    }
}
finally {
    $sourceImg.Dispose()
}

Write-Output "Generated icon: $OutIco ($((Get-Item $OutIco).Length) bytes, $($images.Count) sizes)"
Write-Output "Generated preview: $OutPng ($((Get-Item $OutPng).Length) bytes)"
