# SteamPipe Windows build

SteamPipe deployment is performed locally from the Windows development machine. GitHub Actions continues to build and deploy the itch.io versions, but does not receive Steam credentials or upload Steam depots.

## Local SteamPipe setup

Use a Steamworks upload account with permission for this app. Keep the account credentials and generated config files local; do not commit them.

Export the Windows build from Godot, then run SteamPipe locally with the app and depot VDF files in this directory. Complete Steam Guard on the trusted local machine when SteamCMD requests it.

The local upload should target App ID `5835070` and confirmed Windows Depot ID `5835071`.

For repeat deployments, run this from the project root:

```powershell
.\publish.ps1 -SteamOnly
```

The helper finds the installed SteamCMD, exports the current Windows build, increments the local Steam build number, and uploads it. Set `$env:STEAM_USERNAME` once per PowerShell session, or enter the username when prompted. Build numbers are kept in the ignored `steam/output/build_number.txt` file.

`steam/publish_steam.ps1` remains available as the lower-level direct SteamPipe command when an explicit `-SteamCmd` path is needed. The root `publish.ps1 -SteamOnly` command is the preferred repeat-deployment entry point.

## Release

For a release, export the Windows build and run the local SteamPipe command from the project root. The current VDF sets each upload live on the `public` branch, so verify the build before deploying it.

Update the SteamPipe VDF files if the app's depot configuration changes.
