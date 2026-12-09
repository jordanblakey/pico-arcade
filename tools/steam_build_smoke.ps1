param(
    [string]$BuildExe = (Join-Path $PSScriptRoot "..\builds\windows\PicoArcade.exe"),
    [int]$TimeoutSeconds = 45
)

$ErrorActionPreference = "Stop"
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$resolvedExe = (Resolve-Path $BuildExe).Path
$exeInfo = Get-Item $resolvedExe
if ($exeInfo.Length -lt 1MB) {
    throw "Exported executable is unexpectedly small ($($exeInfo.Length) bytes): $resolvedExe"
}

$exportPresets = Get-Content (Join-Path $repoRoot "export_presets.cfg") -Raw
$embeddedPckSetting = [regex]::Match($exportPresets, 'binary_format/embed_pck=(true|false)')
if (-not $embeddedPckSetting.Success) {
    throw "Could not determine whether the Windows export embeds its PCK."
}
if ($embeddedPckSetting.Groups[1].Value -eq "false") {
    $pckPath = [System.IO.Path]::ChangeExtension($resolvedExe, ".pck")
    if (-not (Test-Path $pckPath -PathType Leaf)) {
        throw "Windows export uses an external PCK, but it is missing: $pckPath"
    }
    Write-Host "Found external project resource package: $pckPath"
}
else {
    Write-Host "Windows export embeds its project resources in the executable."
}

$smokeRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("PicoArcadeSteamSmoke_" + [guid]::NewGuid().ToString("N"))
$smokeAppData = Join-Path $smokeRoot "Roaming"
New-Item -ItemType Directory -Force -Path $smokeAppData | Out-Null
$savePath = Join-Path $smokeAppData "Godot\app_userdata\Pico Arcade\arcade_save.json"
$startInfo = [System.Diagnostics.ProcessStartInfo]::new()
$startInfo.FileName = $resolvedExe
$startInfo.Arguments = "--headless --quit-after 120"
$startInfo.WorkingDirectory = Split-Path $resolvedExe -Parent
$startInfo.UseShellExecute = $false
$startInfo.CreateNoWindow = $true
$startInfo.RedirectStandardOutput = $true
$startInfo.RedirectStandardError = $true
$startInfo.EnvironmentVariables["APPDATA"] = $smokeAppData
$process = $null
$passed = $false

try {
    $process = [System.Diagnostics.Process]::Start($startInfo)
    $stdoutTask = $process.StandardOutput.ReadToEndAsync()
    $stderrTask = $process.StandardError.ReadToEndAsync()
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        $process.Kill()
        $process.WaitForExit()
        throw "Exported game did not quit within $TimeoutSeconds seconds."
    }
    $stdout = $stdoutTask.Result
    $stderr = $stderrTask.Result
    if ($process.ExitCode -ne 0) {
        throw "Exported game exited with code $($process.ExitCode).`n$stdout`n$stderr"
    }
    if (-not (Test-Path $savePath -PathType Leaf)) {
        throw "First launch did not create the expected save file: $savePath`n$stdout`n$stderr"
    }

    $saveData = Get-Content $savePath -Raw | ConvertFrom-Json
    if ($null -eq $saveData.profiles -or $null -eq $saveData.leaderboards -or $null -eq $saveData.settings) {
        throw "First-launch save is missing profiles, leaderboards, or settings: $savePath"
    }

    Write-Host "Export smoke test passed: resources loaded, game exited cleanly, and first-launch save JSON is valid."
    $passed = $true
}
finally {
    if ($null -ne $process) {
        $process.Dispose()
    }
    if ($passed) {
        Remove-Item $smokeRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
    else {
        Write-Warning "Smoke-test data retained for inspection at: $smokeRoot"
    }
}