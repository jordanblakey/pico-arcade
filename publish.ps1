<#
.SYNOPSIS
    Exports Pico Arcade (Web + Windows) and pushes both channels to itch.io via butler.

.EXAMPLE
    .\publish.ps1
    .\publish.ps1 -WebOnly
    .\publish.ps1 -SteamOnly
    .\publish.ps1 -DryRun
#>
param(
    [string]$ItchTarget = "jordanblakey/pico-arcade",
    [string]$GodotExe = (Join-Path $env:LOCALAPPDATA "Programs\Godot\Godot_v4.7.2-stable_win64.exe"),
    [string]$ButlerExe = (Join-Path $env:LOCALAPPDATA "butler\butler.exe"),
    [switch]$WebOnly,
    [switch]$WindowsOnly,
    [switch]$SkipExport,
    [switch]$DryRun,
    [switch]$SteamOnly,
    [string]$SteamUser = $env:STEAM_USERNAME,
    [string]$SteamCmd
)

$ErrorActionPreference = "Stop"

if ($SteamOnly) {
    if ([string]::IsNullOrWhiteSpace($SteamUser)) {
        $SteamUser = Read-Host "Steam username"
    }
    if ([string]::IsNullOrWhiteSpace($SteamCmd)) {
        $steamCmdCandidates = @(
            (Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages\Valve.SteamCMD_Microsoft.Winget.Source_8wekyb3d8bbwe\steamcmd.exe"),
            (Join-Path $PSScriptRoot "tools\steamworks_sdk\sdk\tools\ContentBuilder\builder\steamcmd.exe")
        )
        $SteamCmd = $steamCmdCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    }
    if ([string]::IsNullOrWhiteSpace($SteamCmd) -or -not (Test-Path $SteamCmd)) {
        $steamCmdCommand = Get-Command steamcmd -ErrorAction SilentlyContinue
        if ($steamCmdCommand) { $SteamCmd = $steamCmdCommand.Source }
        else { throw "SteamCMD was not found. Pass -SteamCmd with its location." }
    }

    & (Join-Path $PSScriptRoot "steam\publish_steam.ps1") -SteamCmd $SteamCmd -SteamUser $SteamUser
    exit $LASTEXITCODE
}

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

Write-Host "`nDone! Live at https://jordanblakey.itch.io/pico-arcade" -ForegroundColor Cyan
