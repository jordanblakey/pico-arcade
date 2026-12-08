# SteamPipe Windows build

The GitHub Actions workflow at `.github/workflows/deploy-steam.yml` exports the Windows preset and deploys App ID `5835070` on pushes of tags matching `v*`. It uses Godot 4.7.2 and runs the catalog, integration, and save smoke checks before uploading.

## Configure GitHub secrets

Add these repository secrets before creating a release tag:

- `STEAM_USERNAME`: Steamworks upload account with permission for this app.
- `STEAM_PASSWORD`: Password for that account.
- `STEAM_CONFIG_VDF`: SteamCMD config VDF content used for authentication.

Use an account and credentials intended for CI. Do not commit credentials or the generated config file.

## Release

Push a version tag to start the workflow, for example:

```shell
git tag v1.0.0
git push origin v1.0.0
```

The workflow currently sets the build live on the `default` branch. Change `releaseBranch` in the workflow to a configured private test branch if releases should be tested before going live. App ID `5835070` uses the confirmed Windows Depot ID `5835071`; update the SteamPipe VDF files if the app's depot configuration changes.
