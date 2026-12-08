# SteamPipe Windows build

SteamPipe deployment is performed locally from the Windows development machine. GitHub Actions continues to build and deploy the itch.io versions, but does not receive Steam credentials or upload Steam depots.

## Local SteamPipe setup

Use a Steamworks upload account with permission for this app. Keep the account credentials and generated config files local; do not commit them.

Export the Windows build from Godot, then run SteamPipe locally with the app and depot VDF files in this directory. Complete Steam Guard on the trusted local machine when SteamCMD requests it.

The local upload should target App ID `5835070` and confirmed Windows Depot ID `5835071`.

## Release

For a release, export the Windows build and run the local SteamPipe command from the project root. Keep the release branch set to a private Steam test branch until the build has been verified on the target hardware.

Update the SteamPipe VDF files if the app's depot configuration changes.
