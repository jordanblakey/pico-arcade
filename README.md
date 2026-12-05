<p align="center">
  <img src="marketing/itch-cover.jpg" alt="Pico Arcade Cover" width="540" />
</p>

# Pico Arcade

A PICO-8 palette retro fantasy console featuring a growing collection of 18 classic arcade games — built in **Godot 4** and **GDScript** at true `320×240` (4:3) resolution with 1-bit Silkscreen typography, procedural retro audio, and a curved CRT shader.

**Play in your browser or download on itch.io:** https://jordanblakey.itch.io/pico-arcade

## Screenshots

| Arcade Hub | Space Invaders | Pakku Pakku |
| :---: | :---: | :---: |
| ![Arcade Hub](marketing/screenshots/02_arcade_hub.png) | ![Space Invaders](marketing/screenshots/12_invaders.png) | ![Pakku Pakku](marketing/screenshots/14_pakku.png) |

## Playable Cartridges (6 / 18)

- **Pong (1972)** (`games/pong/pong.tscn`) — Local 2-player paddle rally (`W`/`S` and `↑`/`↓`).
- **Asteroids (1979)** (`games/asteroids/asteroids.tscn`) — Vector ship, splitting rocks, shooting UFOs, and Hyperspace.
- **Breakout (1976)** (`games/breakout/breakout.tscn`) — 5 stages, armored bricks, and Arkanoid power-ups (`W`, `3`, `+`).
- **Snake (1976)** (`games/snake/snake.tscn`) — Grid growth, 2-input turn buffer, Golden Apples, and Turbo boost.
- **Space Invaders (1978)** (`games/invaders/invaders.tscn`) — 55 animated pixel aliens, accelerating 4-note heartbeat, destructible bunkers, and Mystery UFO.
- **Pakku Pakku (1980)** (`games/pakku/pakku.tscn`) — Symmetric maze, 4 authentic ghost AIs, pre-turn cornering, power pellets, and bonus fruits.

## Universal Controls

- **Move / Steer:** Arrow Keys, `WASD`, Gamepad D-Pad, or Left Stick
- **Action A:** `Z`, `Space`, `Enter`, or Gamepad `A`
- **Action B:** `X`, `Shift`, or Gamepad `B`
- **Pause / Menu:** `Esc` or Gamepad `Start`

## Development

1. Open `project.godot` in **Godot 4.7+**.
2. Press `F5` to launch the Arcade Hub (or `F6` to run the currently open scene).

## Publishing to itch.io

Pushes to `main` automatically build and deploy both Web (`:html5`) and Windows (`:windows`) via GitHub Actions. To publish manually:

```powershell
.\publish.ps1
```

Options: `-WebOnly`, `-WindowsOnly`, `-SkipExport`, `-DryRun`.
