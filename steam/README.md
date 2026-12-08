# SteamPipe Windows build

This uploads App ID `5835070` using Windows Depot ID `5835071`. The depot ID was confirmed for this setup; verify it in Steamworks if the app's depots change.

## Requirements

- Godot 4.7.2 with the Windows export template installed.
- SteamCMD, either on `PATH` or at `C:\steamworks_sdk\tools\ContentBuilder\builder\steamcmd.exe`.
- A Steamworks account with permission to upload builds for this app. Set `STEAM_USERNAME` or pass `-SteamUser`; SteamCMD prompts for the password and Steam Guard code.
- A configured Steamworks branch for testing before attempting to make the build available to players.

## Upload

From the repository root, set the Steamworks login and run:

```powershell
$env:STEAM_USERNAME = "your_steamworks_login"
.\steam\publish_steam.ps1
```

Override tool paths when needed:

```powershell
.\steam\publish_steam.ps1 -GodotExe "C:\path\to\godot.exe" -SteamCmd "C:\path\to\steamcmd.exe"
```

The script exports the `Windows Desktop` preset to `builds\windows\PicoArcade.exe`, then runs SteamCMD with the app build script. The current export preset embeds the PCK in the executable. Upload logs and build artifacts go under `steam\output\`, which is ignored by Git.

`SetLive` is intentionally empty: uploading does not publish the build to a branch. Review the build in Steamworks, then explicitly set it live on the private test branch. Promote it to `default` only after testing.
