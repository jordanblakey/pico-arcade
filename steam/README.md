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

## Steam Cloud Saves

The game stores profiles, settings, and leaderboards in `user://arcade_save.json`. Godot resolves this on Windows to `%APPDATA%\Godot\app_userdata\Pico Arcade\arcade_save.json`. Steam Auto-Cloud can sync this file directly; no Steamworks runtime plugin or save-format change is required.

In Steamworks, open the app's **Steam Cloud Settings** and set a per-user quota (1 MB and 10 files are ample for the current single JSON save). Add this Auto-Cloud Root Path:

| Setting | Value |
| --- | --- |
| Root | `WinAppDataRoaming` |
| Subdirectory | `Godot/app_userdata/Pico Arcade` |
| Pattern | `arcade_save.json` |
| OS Restriction | `Cross-Platform` |
| Recursive | Off |

The `Cross-Platform` setting alone does not configure alternate save locations; Steamworks labels this state **Future Support Enabled** until root overrides are added for other native operating systems. Pico Arcade currently ships a Windows build only. Steam Deck runs that build through Proton, so verify its actual Auto-Cloud path in Steam before claiming Deck sync works; do not use the native Linux Godot path as a Proton override.

Save and publish the Cloud settings. In the store page editor, also enable **Steam Cloud** under **Store Presence > Basic Info > Supported Features**, then publish the store page changes so the feature is advertised. Steam syncs matching files before launch and after exit. Test by launching the game through Steam, creating a profile or high score, exiting, and confirming the cloud upload; then install/run on a second device and confirm the save downloads. Steam's `cloud_log.txt` under the Steam installation's `logs` folder records Auto-Cloud activity. Verify the Windows build on Steam Deck as well.

If a separate demo app is added later, use Steamworks' **Shared cloud APP ID** setting to share its save data with full app `5835070`, and verify both builds use the same compatible save path and schema.

## Release

For a release, export the Windows build and run the local SteamPipe command from the project root. The current VDF sets each upload live on the `public` branch, so verify the build before deploying it.

Update the SteamPipe VDF files if the app's depot configuration changes.
