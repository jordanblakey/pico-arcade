[CmdletBinding()]
param(
    [string]$Output = "marketing/pico_arcade_gameplay_supercut_2k.mp4",
    [switch]$KeepTemp
)

$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$ffmpeg = (Get-Command ffmpeg.exe -ErrorAction SilentlyContinue).Source
if (-not $ffmpeg) {
    $ffmpeg = "C:\Users\jorda\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-8.1-full_build\bin\ffmpeg.exe"
}
if (-not (Test-Path -LiteralPath $ffmpeg)) {
    throw "ffmpeg.exe was not found. Install FFmpeg or pass it on PATH."
}

$catalog = @(
    "ping", "brickout", "slither", "tankduel", "astrointruders", "spacerocks",
    "moondrop", "pakku", "skyshield", "crawler", "toady", "zalaxa",
    "vortex", "starguard", "roborampage", "linecut", "fusefall", "tetromino"
)
$gameNames = @{
    ping = "PING"
    brickout = "BRICKOUT"
    slither = "SLITHER"
    tankduel = "TANK DUEL"
    astrointruders = "ASTRO INTRUDERS"
    spacerocks = "SPACE ROCKS"
    moondrop = "MOON DROP"
    pakku = "PAKKU"
    skyshield = "SKY SHIELD"
    crawler = "CRAWLER"
    toady = "TOADY"
    zalaxa = "ZALAXA"
    vortex = "VORTEX"
    starguard = "STAR GUARD"
    roborampage = "ROBO RAMPAGE"
    linecut = "LINE CUT"
    fusefall = "FUSEFALL"
    tetromino = "TETROMINO"
}
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("pico_arcade_supercut_" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
$clipList = Join-Path $tempRoot "clips.txt"
$clipPaths = @()

Add-Type -AssemblyName System.Drawing

try {
    foreach ($gameId in $catalog) {
        $gameName = $gameNames[$gameId]
        $gameDir = Join-Path $tempRoot $gameId
        $framesDir = Join-Path $gameDir "frames"
        New-Item -ItemType Directory -Path $framesDir -Force | Out-Null

        $frameNumber = 0
        for ($page = 0; $page -lt 3; $page++) {
            $sheetPath = Join-Path $root ("demos\{0}_{1}.png" -f $gameId, $page)
            if (-not (Test-Path -LiteralPath $sheetPath)) {
                throw "Missing demo sheet: $sheetPath"
            }
            $sheet = [System.Drawing.Bitmap]::new($sheetPath)
            try {
                for ($row = 0; $row -lt 16; $row++) {
                    for ($column = 0; $column -lt 10; $column++) {
                        $frame = $sheet.Clone([System.Drawing.Rectangle]::new($column * 320, $row * 240, 320, 240), $sheet.PixelFormat)
                        try {
                            $framePath = Join-Path $framesDir ("frame_{0:D5}.png" -f $frameNumber)
                            $frame.Save($framePath, [System.Drawing.Imaging.ImageFormat]::Png)
                        } finally {
                            $frame.Dispose()
                        }
                        $frameNumber++
                    }
                }
            } finally {
                $sheet.Dispose()
            }
        }
        if ($frameNumber -ne 480) {
            throw "$gameName produced $frameNumber frames instead of 480."
        }

        $clipPath = Join-Path $gameDir "$gameId.mp4"
        $audioPath = Join-Path $root ("demos\{0}.ogg" -f $gameId)
        $inputPattern = Join-Path $framesDir "frame_%05d.png"
        & $ffmpeg -hide_banner -loglevel error -y -framerate 60 -i $inputPattern -i $audioPath `
            -vf "scale=1920:1440:flags=neighbor,pad=2560:1440:320:0:black" `
            -t 8 -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p `
            -c:a aac -b:a 160k -ar 48000 -ac 2 -shortest $clipPath
        if ($LASTEXITCODE -ne 0) {
            throw "ffmpeg failed while encoding $gameName."
        }
        $clipPaths += $clipPath
        Write-Output ("Encoded {0}/18: {1}" -f $clipPaths.Count, $gameName)
    }

    $clipPaths | ForEach-Object { "file '$($_ -replace "'", "'\''")'" } | Set-Content -LiteralPath $clipList -Encoding ascii
    $outputPath = Join-Path $root $Output
    New-Item -ItemType Directory -Path (Split-Path -Parent $outputPath) -Force | Out-Null
    & $ffmpeg -hide_banner -loglevel error -y -f concat -safe 0 -i $clipList -c copy $outputPath
    if ($LASTEXITCODE -ne 0) {
        throw "ffmpeg failed while concatenating the supercut."
    }
    Write-Output "Created: $outputPath"
} finally {
    if (-not $KeepTemp) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    } else {
        Write-Output "Temporary files kept at: $tempRoot"
    }
}
