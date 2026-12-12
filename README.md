<p align="center">
  <img src="./marketing/artwork/itch_cover.png" alt="Pico Arcade Cover" width="540" />
</p>

# Pico Arcade

A 16-color retro 4:3 CRT fantasy console featuring a complete collection of **18 classic arcade cabinets** — built in **Godot 4** and **GDScript** at true `320×240` resolution with a PICO-8-inspired palette, 1-bit Silkscreen typography, a curved CRT shader, 18 recorded 60 FPS Attract Mode demos, and a custom **Atari POKEY-inspired musical sound chip** where every cabinet has its own dedicated scale.

**Play in your browser or download on itch.io:** https://jordanblakey.itch.io/pico-arcade

Steam Store Page Coming Soon, AppID 5835070.

## Screenshots

| Arcade Hub | Tank Duel |
| :---: | :---: |
| ![Arcade Hub](marketing/screenshots/03_arcade_hub.png) | ![Tank Duel](marketing/screenshots/11_tankduel.png) |
| **Pakku** | **Robo Rampage** |
| ![Pakku](marketing/screenshots/19_pakku.png) | ![Robo Rampage](marketing/screenshots/33_barrelrun.png) |
| **Fusefall** | **Line Cut** |
| ![Fusefall](marketing/screenshots/37_blastman.png) | ![Line Cut](marketing/screenshots/35_linecut.png) |

## Playable Cabinets (18 / 18 Complete)

- **Ping** *(1972 · C Major)* (`games/ping/ping.tscn`) — Classic 1P vs CPU (Easy/Normal/Hard with smash & fake-out curveballs) & 2P Local paddle rally (Keyboard & 2-Gamepad support) with curveball spin, timed Power Smashes, rally streak scoring, and endless 1P set progression.
- **Brickout** *(1976 · C Major)* (`games/brickout/brickout.tscn`) — 5 stages, armored bricks, power-ups (`W`, `3`, `+`), and ascending major-scale brick rows.
- **Slither** *(1976 · F Lydian)* (`games/slither/slither.tscn`) — Grid growth, 2-input turn buffer, Golden Apples, Turbo boost, and directional turn chimes.
- **Tank Duel** *(1977 · G Mixolydian)* (`games/tankduel/tankduel.tscn`) — Twin-stick / WASD+Mouse ricochet tank battles across 3 arenas with BFS 4-class tactical AI, predictive bank shots, shell clashing, and 3-HP shields.
- **Astro Intruders** *(1978 · C Phrygian)* (`games/astrointruders/astrointruders.tscn`) — 55 animated pixel aliens, accelerating 4-note Phrygian march, destructible bunkers, and Mystery UFO.
- **Space Rocks** *(1979 · A Minor)* (`games/spacerocks/spacerocks.tscn`) — Vector ship, splitting rocks, shooting saucers, Hyperspace, and accelerating 2-note heartbeat.
- **Moon Drop** *(1979 · D Dorian)* (`games/moondrop/moondrop.tscn`) — Vector-inspired lunar lander with scarce fuel-as-life, 2X/3X/5X pads, live flight telemetry, Stage 2+ solar wind & floating fuel pods, and Stage 3+ micrometeorites.
- **Pakku** *(1980 · C Major)* (`games/pakku/pakku.tscn`) — Symmetric maze, 4 distinct ghost AIs, pre-turn cornering, power pellets, bonus fruits, and custom 2-voice chiptune jingle.
- **Sky Shield** *(1980 · F♯ Harmonic Minor)* (`games/skyshield/skyshield.tscn`) — 3 interceptor batteries, 6 cities, splitting MIRV warheads, Stage 2+ Smart Bombs & Bomber Jet / Orbital Satellite, and dual 1:1 Mouse + Gamepad crosshair.
- **Crawler** *(1981 · G Diminished)* (`games/crawler/crawler.tscn`) — Splitting crawler chain, 4-HP mushroom field, diving Spider, Spore Beetle, Blight Wasp, and dual 1:1 Mouse + Gamepad controls.
- **Toady** *(1981 · D Major Pentatonic)* (`games/toady/toady.tscn`) — 5-lane highway, 5-lane river with drifting logs & 4-stage diving turtles, 5 home bays, bonus fireflies, Stage 2 median snake, and Stage 3+ snapping alligators.
- **Zalaxa** *(1981 · B♭ Hirajoshi)* (`games/zalaxa/zalaxa.tscn`) — Swooping enemy squadrons, 2-HP Commander Bosses, Stage 2+ Tractor Beam capture & Dual Fighter rescue, and every-3rd-stage Challenging Stages.
- **Vortex** *(1981 · E Whole-Tone)* (`games/vortex/vortex.tscn`) — 3D perspective color-vector tube shooter with 6 web shapes, Flippers, Tankers, Spikers, Fuseballs, Superzapper, and high-speed Warp Tunnels.
- **Star Guard** *(1981 · F Minor)* (`games/starguard/starguard.tscn`) — Horizontal wrap-around planet defense with live top Scanner Radar, Lander abduction & mid-air Humanoid rescues, Mutants, Smart Bombs, and Wave 2+ Bombers & Pods.
- **Robo Rampage** *(1981 · C Blues)* (`games/roborampage/roborampage.tscn`) — Classic single-screen girder platformer with ladders, jump-over-barrel bonuses, oil-drum fireballs, smashing Hammer frenzy, Stage 2+ wild bouncing barrels, and 4 cycling stage color themes.
- **Line Cut** *(1981 · C Octatonic)* (`games/linecut/linecut.tscn`) — Territory-claiming laser-line arcade with Fast (1×) & Slow (2×) cuts, stalling Fuse burn, Sparx perimeter chasers, bouncing neon Qix ribbons, and Stage 3+ Split-Qix bonuses.
- **Fusefall** *(1983 · B♭ Major)* (`games/fusefall/fusefall.tscn`) — 19×13 destructible maze run with corner-sliding movement, chain-reaction cross blasts, hidden Exit Portal & charge/range/speed upgrades, 3 enemy tiers, hold-B 2× fast-forward, and 40-bar 3-voice BGM.
- **Tetromino** *(1984 · A Harmonic Minor)* (`games/tetromino/tetromino.tscn`) — Classic 10×20 falling-block puzzle with 7-bag randomizer, wall kicks, Ghost Piece, DAS/ARR, Hard/Soft Drop, Next preview, 3 full-length BGM tracks (including Bach's BWV 814 Menuet), and pitch-locked panic tempo.

## Universal Controls

- **Move / Steer:** Arrow Keys, `WASD`, Gamepad D-Pad, or Left Stick *(plus 1:1 Mouse for trackball games like Crawler)*
- **Action A:** `Z`, `Space`, `Enter`, Left Click, or Gamepad `A`
- **Action B:** `X`, `Shift`, or Gamepad `B`
- **Pause / Audio / Hub:** `Esc`, `P`, `Tab`, or Gamepad `Start` *(plus `F11` for Fullscreen)*

## Development

1. Open `project.godot` in **Godot 4.7+**.
2. Press `F5` to launch the Arcade Hub (or `F6` to run the currently open scene).
3. Keep the playable-cabinet count and list current when adding or rebranding a game.

## Marketing Assets

- Store cover art and screenshots in `marketing/`, which contains `.gdignore` so Godot does not import these assets into game builds.
- To refresh screenshots of the Profile Menu, Hub, Info Modal, and each playable cabinet plus its Pause Menu, run `.\marketing\capture.ps1`. It uses windowed Godot rather than `--headless` so the GPU can render frames; the capture script iterates `ArcadeCatalog.ENTRIES`.
- Record attract demos from `DEBUG MENU > RECORD 8s DEMO`. Recording saves three WebGL2-safe `3200×3840` PNGs and encodes 22kHz mono audio as `.ogg` with `ffmpeg`, falling back to `.wav`, on a background thread.

## Publishing to itch.io

Pushes to `main` automatically build and deploy both Web (`:html5`) and Windows (`:windows`) via GitHub Actions. To publish manually:

```powershell
.\publish.ps1
```

Options: `-WebOnly`, `-WindowsOnly`, `-SkipExport`, `-DryRun`.

When adding or rebranding a playable cabinet, review the live listing's tagline, game list, cover, and screenshots as well.

## Publishing to Steam

SteamPipe uploads run locally so Steam credentials stay on the trusted development machine. From the project root:

```powershell
.\publish.ps1 -SteamOnly
```

This exports the Windows build and uploads it to Steam App `5835070`, Depot `5835071`. Set `$env:STEAM_USERNAME` once per PowerShell session, or enter the username when prompted. SteamCMD may request the account password and Steam Guard code.

The SteamPipe implementation remains in [`steam/publish_steam.ps1`](steam/publish_steam.ps1); use it directly only when an explicit SteamCMD path is needed.

## License & Attributions

Copyright © 2026 Jordan Blakey. All Rights Reserved. See [LICENSE](LICENSE) for full terms and [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) for third-party open-source attributions (Godot Engine & Silkscreen typeface).
