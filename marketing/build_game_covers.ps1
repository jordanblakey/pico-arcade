$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing

$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$outputDir = Join-Path $root "marketing/covers"
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null

$covers = @(
    @{ Id = "fusefall"; Title = "FUSEFALL"; Source = "37_blastman.png"; Accent = "#ff9f1c" }
    @{ Id = "starguard"; Title = "STAR GUARD"; Source = "31_starguard.png"; Accent = "#ff7f11" }
    @{ Id = "toady"; Title = "TOADY"; Source = "25_toady.png"; Accent = "#00e436" }
    @{ Id = "crawler"; Title = "CRAWLER"; Source = "23_crawler.png"; Accent = "#ff77a8" }
)

function Fit-Image($graphics, $image, $bounds) {
    $scale = [Math]::Max($bounds.Width / $image.Width, $bounds.Height / $image.Height)
    $width = [int]($image.Width * $scale)
    $height = [int]($image.Height * $scale)
    $x = $bounds.X + [int](($bounds.Width - $width) / 2)
    $y = $bounds.Y + [int](($bounds.Height - $height) / 2)
    $graphics.DrawImage($image, $x, $y, $width, $height)
}

function New-Cover($cover) {
    $canvas = [Drawing.Bitmap]::new(1200, 675)
    $graphics = [Drawing.Graphics]::FromImage($canvas)
    $graphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::None
    $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::Half
    $graphics.Clear([Drawing.Color]::FromArgb(7, 10, 20))

    $sourcePath = Join-Path $root ("marketing/screenshots/{0}" -f $cover.Source)
    $source = [Drawing.Image]::FromFile($sourcePath)
    try { Fit-Image $graphics $source ([Drawing.Rectangle]::new(0, 70, 1200, 605)) } finally { $source.Dispose() }

    $shade = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(95, 0, 0, 0))
    $graphics.FillRectangle($shade, 0, 70, 1200, 605)
    $shade.Dispose()

    $accent = [Drawing.ColorTranslator]::FromHtml($cover.Accent)
    $graphics.FillRectangle([Drawing.Brushes]::Black, 0, 0, 1200, 70)
    $graphics.FillRectangle([Drawing.SolidBrush]::new($accent), 0, 66, 1200, 4)
    $font = [Drawing.Font]::new("Consolas", 34, [Drawing.FontStyle]::Bold)
    $brush = [Drawing.SolidBrush]::new([Drawing.Color]::White)
    $graphics.DrawString($cover.Title, $font, $brush, 36, 16)
    $font.Dispose()
    $brush.Dispose()

    $border = [Drawing.Pen]::new($accent, 6)
    $graphics.DrawRectangle($border, 14, 14, 1172, 647)
    $border.Dispose()
    $path = Join-Path $outputDir ("{0}.png" -f $cover.Id)
    $canvas.Save($path, [Drawing.Imaging.ImageFormat]::Png)
    $graphics.Dispose()
    $canvas.Dispose()
    Write-Output "Created: $path"
}

foreach ($cover in $covers) { New-Cover $cover }

# Line Cut uses the existing player colors and territory language in a Texas-inspired layout.
$canvas = [Drawing.Bitmap]::new(1200, 675)
$graphics = [Drawing.Graphics]::FromImage($canvas)
$graphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::None
$graphics.Clear([Drawing.Color]::FromArgb(255, 247, 237))
$red = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(191, 35, 55))
$blue = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(29, 43, 83))
$graphics.FillRectangle($red, 0, 0, 1200, 225)
$graphics.FillRectangle($red, 0, 450, 1200, 225)
$graphics.FillRectangle($blue, 0, 0, 430, 675)
$red.Dispose()
$blue.Dispose()

$star = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255, 241, 232))
$points = [Drawing.Point[]]@([Drawing.Point]::new(215, 210), [Drawing.Point]::new(231, 262), [Drawing.Point]::new(286, 262), [Drawing.Point]::new(242, 294), [Drawing.Point]::new(258, 346), [Drawing.Point]::new(215, 315), [Drawing.Point]::new(172, 346), [Drawing.Point]::new(188, 294), [Drawing.Point]::new(144, 262), [Drawing.Point]::new(199, 262))
$graphics.FillPolygon($star, $points)
$star.Dispose()
$font = [Drawing.Font]::new("Consolas", 38, [Drawing.FontStyle]::Bold)
$titleBrush = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(29, 43, 83))
$graphics.DrawString("LINE CUT", $font, $titleBrush, 500, 35)
$font.Dispose()
$titleBrush.Dispose()
$subFont = [Drawing.Font]::new("Consolas", 18, [Drawing.FontStyle]::Bold)
$subBrush = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(191, 35, 55))
$graphics.DrawString("CLAIM THE FIELD", $subFont, $subBrush, 505, 95)
$subFont.Dispose()
$subBrush.Dispose()
$border = [Drawing.Pen]::new([Drawing.Color]::FromArgb(29, 43, 83), 8)
$graphics.DrawRectangle($border, 12, 12, 1176, 651)
$border.Dispose()
$linecutPath = Join-Path $outputDir "linecut.png"
$canvas.Save($linecutPath, [Drawing.Imaging.ImageFormat]::Png)
$graphics.Dispose()
$canvas.Dispose()
Write-Output "Created: $linecutPath"