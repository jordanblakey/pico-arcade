<#
.SYNOPSIS
    Exports the Windows build and uploads it to SteamPipe without setting it live.

.EXAMPLE
    $env:STEAM_USERNAME = "your_steamworks_login"
    .\steam\publish_steam.ps1
#>
param(
    [string]$GodotExe = (Join-Path $env:LOCALAPPDATA "Programs\Godot\Godot_v4.7.2-stable_win64.exe"),
    [string]$SteamCmd = "C:\steamworks_sdk\tools\ContentBuilder\builder\steamcmd.exe",
    [string]$SteamUser = $env:STEAM_USERNAME
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $GodotExe)) {
    $godotCommand = Get-Command godot -ErrorAction SilentlyContinue
    if ($godotCommand) {
        $GodotExe = $godotCommand.Source
    }
    else {
        throw "Godot executable not found at '$GodotExe' or in PATH."
    }
}

if (-not (Test-Path $SteamCmd)) {
    $steamCmdCommand = Get-Command steamcmd -ErrorAction SilentlyContinue
    if ($steamCmdCommand) {
        $SteamCmd = $steamCmdCommand.Source
    }
    else {
        throw "SteamCMD not found at '$SteamCmd' or in PATH. Pass -SteamCmd with its location."
    }
}

if ([string]::IsNullOrWhiteSpace($SteamUser)) {
    throw "Set `$env:STEAM_USERNAME or pass -SteamUser your Steamworks login."
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$buildDir = Join-Path $repoRoot "builds\windows"
$buildExe = Join-Path $buildDir "PicoArcade.exe"
$appBuildVdf = Join-Path $PSScriptRoot "app_build_5835070.vdf"

New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $PSScriptRoot "output") | Out-Null

Write-Host "==> Exporting Windows Desktop build..." -ForegroundColor Cyan
& $GodotExe --headless --path $repoRoot --export-release "Windows Desktop" $buildExe
if ($LASTEXITCODE -ne 0) {
    throw "Windows export failed (exit $LASTEXITCODE)."
}
if (-not (Test-Path $buildExe)) {
    throw "Windows export completed without producing '$buildExe'."
}

Write-Host "==> Uploading build to SteamPipe. SteamCMD may prompt for your password and Steam Guard code." -ForegroundColor Cyan
Push-Location $PSScriptRoot
try {
    & $SteamCmd +login $SteamUser +run_app_build $appBuildVdf +quit
    if ($LASTEXITCODE -ne 0) {
        throw "SteamPipe upload failed (exit $LASTEXITCODE)."
    }
}
finally {
    Pop-Location
}

Write-Host "Upload complete. The build was not set live; review it in Steamworks and select a branch when ready." -ForegroundColor Green
