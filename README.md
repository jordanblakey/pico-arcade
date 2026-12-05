# Godot Arcade

A growing collection of classic arcade game clones built while learning **Godot 4** and **GDScript**.

**Play in your browser or download on itch.io:** https://jordanblakey.itch.io/godot-arcade

## Games

- **Arcade Hub** (`hub/arcade_hub.tscn`) — Retro launcher menu. Press `Esc` from any game to return to the hub.
- **Pong** (`games/pong/pong.tscn`) — Local 2-player (`W`/`S` and `↑`/`↓`).
- **Asteroids — Neon Vector Edition** (`games/asteroids/asteroids.tscn`) — Procedural vector graphics, splitting rocks, waves, persistent high score, and synthesized retro audio.
  - `A`/`D` or `←`/`→`: Rotate
  - `W` or `↑`: Thrust
  - `Space` or Left Click: Fire
  - `Shift`: Hyperspace Warp

## Development

1. Open `project.godot` in **Godot 4.7+**.
2. Press `F5` to launch the Arcade Hub (or `F6` to run the currently open scene).

## Publishing to itch.io

Export both Web (HTML5) and Windows (`.exe`) builds and push them in place via `butler`:

```powershell
.\publish.ps1
```

Options: `-WebOnly`, `-WindowsOnly`, `-SkipExport`, `-DryRun`.
