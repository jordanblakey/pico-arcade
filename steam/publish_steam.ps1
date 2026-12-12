<#
.SYNOPSIS
    Exports the Windows build and uploads it to the public Steam branch.

.EXAMPLE
    $env:STEAM_USERNAME = "your_steamworks_login"
    .\steam\publish_steam.ps1
#>
param(
    [string]$GodotExe = (Join-Path $env:LOCALAPPDATA "Programs\Godot\Godot_v4.7.2-stable_win64.exe"),
    [string]$SteamCmd = (Join-Path $PSScriptRoot "..\tools\steamworks_sdk\sdk\tools\ContentBuilder\builder\steamcmd.exe"),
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
$outputDir = Join-Path $PSScriptRoot "output"
$versionFile = Join-Path $outputDir "build_number.txt"
$generatedAppBuildVdf = Join-Path $PSScriptRoot "app_build_5835070.generated.vdf"
$projectFile = Join-Path $repoRoot "project.godot"

New-Item -ItemType Directory -Force -Path $buildDir | Out-Null
New-Item -ItemType Directory -Force -Path $outputDir | Out-Null

$buildNumber = 0
if (Test-Path $versionFile) {
    $storedBuildNumber = Get-Content $versionFile -Raw
    if (-not [int]::TryParse($storedBuildNumber.Trim(), [ref]$buildNumber)) {
        throw "Invalid build number in '$versionFile'."
    }
}
$buildNumber++
Set-Content -Path $versionFile -Value $buildNumber -NoNewline

$projectContents = Get-Content $projectFile -Raw
$projectContents = $projectContents -replace 'config/version="[^"]*"', ('config/version="1.0.{0}"' -f $buildNumber)
Set-Content -Path $projectFile -Value $projectContents -NoNewline

Write-Host "==> Exporting Windows Desktop build..." -ForegroundColor Cyan
$exportLog = Join-Path $buildDir "godot-export.log"
$exportErrorLog = Join-Path $buildDir "godot-export-error.log"
$exportProcess = Start-Process -FilePath $GodotExe `
    -ArgumentList @("--headless", "--path", $repoRoot, "--export-release", '"Windows Desktop"', $buildExe) `
    -WorkingDirectory $repoRoot `
    -RedirectStandardOutput $exportLog `
    -RedirectStandardError $exportErrorLog `
    -Wait `
    -PassThru
if ($exportProcess.ExitCode -ne 0) {
    $exportDetails = @(
        if (Test-Path $exportLog) { Get-Content $exportLog -Tail 30 }
        if (Test-Path $exportErrorLog) { Get-Content $exportErrorLog -Tail 30 }
    ) | Out-String
    throw "Windows export failed (exit $($exportProcess.ExitCode)).`n$exportDetails"
}
if (-not (Test-Path $buildExe)) {
    throw "Windows export completed without producing '$buildExe'."
}

Write-Host "==> Running the exported Windows build smoke test..." -ForegroundColor Cyan
& (Join-Path $repoRoot "tools\steam_build_smoke.ps1") -BuildExe $buildExe

$appBuildContents = Get-Content $appBuildVdf -Raw
$appBuildContents = $appBuildContents -replace '"Desc"\s+"[^"]*"', ('"Desc" "Pico Arcade - Windows Build v{0}"' -f $buildNumber)
Set-Content -Path $generatedAppBuildVdf -Value $appBuildContents -NoNewline

Write-Host "==> Uploading build to SteamPipe. SteamCMD may prompt for your password and Steam Guard code." -ForegroundColor Cyan
Push-Location $PSScriptRoot
try {
    & $SteamCmd +login $SteamUser +run_app_build $generatedAppBuildVdf +quit
    if ($LASTEXITCODE -ne 0) {
        throw "SteamPipe upload failed (exit $LASTEXITCODE)."
    }
}
finally {
    Pop-Location
    Remove-Item $generatedAppBuildVdf -Force -ErrorAction SilentlyContinue
}

Write-Host "Upload complete. Build v$buildNumber was set live on the public Steam branch." -ForegroundColor Green
