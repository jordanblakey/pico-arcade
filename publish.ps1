<#
.SYNOPSIS
    Exports Godot Arcade (Web + Windows) and pushes both channels to itch.io via butler.

.EXAMPLE
    .\publish.ps1
    .\publish.ps1 -WebOnly
    .\publish.ps1 -DryRun
#>
param(
    [string]$ItchTarget = "jordanblakey/godot-arcade",
    [string]$GodotExe = (Join-Path (Split-Path $PSScriptRoot -Parent) "Godot_v4.7.2-stable_win64.exe"),
    [string]$ButlerExe = (Join-Path $env:LOCALAPPDATA "butler\butler.exe"),
    [switch]$WebOnly,
    [switch]$WindowsOnly,
    [switch]$SkipExport,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $GodotExe)) {
    throw "Godot executable not found at: $GodotExe"
}
if (-not (Test-Path $ButlerExe)) {
    $cmd = Get-Command butler -ErrorAction SilentlyContinue
    if ($cmd) { $ButlerExe = $cmd.Source }
    else { throw "butler not found at $ButlerExe or in PATH." }
}

$webDir = Join-Path $PSScriptRoot "builds\web"
$winDir = Join-Path $PSScriptRoot "builds\windows"
New-Item -ItemType Directory -Force -Path $webDir, $winDir | Out-Null

$doWeb = -not $WindowsOnly
$doWin = -not $WebOnly

if (-not $SkipExport) {
    if ($doWeb) {
        Write-Host "`n==> Exporting Web (HTML5)..." -ForegroundColor Cyan
        & $GodotExe --headless --path $PSScriptRoot --export-release "Web" 2>&1 | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "Web export failed (exit $LASTEXITCODE)." }
    }
    if ($doWin) {
        Write-Host "`n==> Exporting Windows Desktop (.exe)..." -ForegroundColor Cyan
        & $GodotExe --headless --path $PSScriptRoot --export-release "Windows Desktop" 2>&1 | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "Windows export failed (exit $LASTEXITCODE)." }
    }
}

if ($DryRun) {
    Write-Host "`n==> DryRun enabled - skipping butler push." -ForegroundColor Yellow
    exit 0
}

if ($doWeb) {
    Write-Host "`n==> Pushing Web build to ${ItchTarget}:html5 ..." -ForegroundColor Green
    & $ButlerExe push $webDir "${ItchTarget}:html5"
    if ($LASTEXITCODE -ne 0) { throw "butler push :html5 failed." }
}

if ($doWin) {
    Write-Host "`n==> Pushing Windows build to ${ItchTarget}:windows ..." -ForegroundColor Green
    & $ButlerExe push $winDir "${ItchTarget}:windows"
    if ($LASTEXITCODE -ne 0) { throw "butler push :windows failed." }
}

Write-Host "`nDone! Live at https://jordanblakey.itch.io/godot-arcade" -ForegroundColor Cyan
