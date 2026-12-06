<#
.SYNOPSIS
    Launches Pico Arcade briefly (windowed, GPU-rendered) to regenerate all
    marketing screenshots in marketing/screenshots/ from hub/arcade_hub.gd CATALOG.
#>
param(
    [string]$GodotExe = (Join-Path $env:LOCALAPPDATA "Programs\Godot\Godot_v4.7.2-stable_win64.exe")
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path $PSScriptRoot -Parent
$scriptPath = Join-Path $PSScriptRoot "capture_screenshots.gd"

if (-not (Test-Path $GodotExe)) {
    throw "Godot executable not found at: $GodotExe"
}

Write-Host "Capturing Pico Arcade screenshots..." -ForegroundColor Cyan
& $GodotExe --path $projectRoot --script $scriptPath 2>&1 | Out-Host
Write-Host "Screenshots saved to: $(Join-Path $PSScriptRoot 'screenshots')" -ForegroundColor Green
