# Pico Arcade — Agent & Design Standards

Authoritative standards for building, styling, and verifying **Pico Arcade** cartridges in Godot 4 (`4.7.2+`) and GDScript.

## 1. Visual Standard (Strict Fantasy Console)
- **Native Resolution & Aspect Ratio:** True **`320×240` (4:3)** rendered inside a `SubViewport` (`canvas_item_default_texture_filter = 0` Nearest) and displayed via a `TextureRect` (`800×600`, `texture_filter = 1` Nearest) inside `shared/arcade_cabinet.tscn`.
- **Palette:** Strict **PICO-8 16-color palette** (`res://shared/pico8.gd`), **100% opaque**, **zero alpha blending**, **zero gradients**.
- **Particles & FX:** Discrete palette-stepped pixel bursts (`shared/pixel_burst.gd` or inline 2×2 → 1×1 sparks).
- **Typography:** 1-bit pixel font **Silkscreen** (`res://shared/fonts/Silkscreen-Regular.ttf`, `antialiasing=0`), strictly at integer multiples of `8px` (`8px` body/HUD, `16px` headers/banners). Never use Unicode arrows (`←/→/↑`) that render as tofu in WebGL — use ASCII (`LEFT/RIGHT`, `UP`).
- **Overlaid Banners:** Wave/Stage/Ready announcements rendered over busy playfields must sit inside a solid `P8.BLACK` box with a crisp 1px PICO-8 border (white or accent color).
- **CRT Shader:** Desktop uses `shared/crt.gdshader` (with mipmap bloom); WebGL uses `shared/crt_web.gdshader` (no `filter_linear_mipmap` so Chrome WebGL2 stays locked at 60 FPS).

## 2. Audio Standard (Pico-POKEY + Per-Cartridge Musical Key)
- **Unified Sound Chip:** All SFX and jingles are synthesized procedurally in `shared/retro_sfx.gd` using **Pico-POKEY** hardware constraints:
  - **4 waveforms only (zero smooth sine waves):** `square`, `pulse25`, 5-bit LFSR metallic `poly5`, and 17-bit LFSR `noise17`.
  - **60Hz register stepping** (`TICK_HZ = 60.0`) on sweeps and envelopes.
  - **4-bit volume quantization** (`_q4()`, 16 discrete levels).
- **Harmonic Cohesion Rule:** Every cartridge has a **dedicated musical key/mode**. **Every sound inside that cartridge** — including gameplay SFX, bounces, enemy cues, **Extra Life**, **Wave/Stage Clear**, and death jingles — **must be tuned to that cartridge's key/scale** and played with **`0.0` pitch jitter** so pitched notes stay dead-on in 12-TET. Prefer **fast scale-locked micro-arpeggios** (15–60ms per step via `RetroSFX.build_scale()`) over unquantized pitch sweeps so even zaps and thumps stay harmonically pure.
- **Current Scale Map:**
  - `Brickout` — C Major (`C4` paddle, `G4` side walls, `C5–C6` brick rows, `C6` top wall)
  - `Space Rocks` — A Minor (`A2↔C3` minor-3rd heartbeat, `A2/C3/E3` triad rocks, `A6→E5` laser, `A1` thrust, `A4-C5-E5-A5` extra life)
  - `Pakku` — C Major / Mixolydian
  - `Astro Intruders` — C Phrygian / C Minor (`F2-Eb2-D2-C2` march)
  - `Slither` — F Lydian
  - `Crawler` — G Diminished / POKEY percussive
  - Planned: `Toady` (D Major Pentatonic), `Xalaxa` (B♭ Hirajoshi), `Vortex` (E Whole-Tone), `Moon Drop` (D Dorian), `Sky Shield` (F♯ Harmonic Minor), `Line Cut` (Octatonic/Chromatic).

## 3. Shared Wrapper, HUD & Controls
- **Use `shared/arcade_cabinet.tscn`:** New cartridges should inherit `shared/arcade_cabinet.tscn` (`extends ArcadeCabinet`) and call `mount_world(...)` instead of duplicating `SubViewport` / `RetroSFX` / `ControlsLabel` boilerplate.
- **Unified Score Formatting:** Every HUD, shared Game Over modal, and Hub Top-3 leaderboard uses **`SCORE %06d`** and **`HI %06d`** (6 digits everywhere; never `BEST` or `SC`).
- **Shared Modals:** All games emit `game_over_triggered(score, best, rank)` and delegate to `ArcadeManager.show_game_over(...)` (which displays inline Gold/Silver/Bronze podium medals) and the shared Pause Menu (with persistent SFX Volume/Mute).
- **Universal Controls:** Use `arcade_up/down/left/right`, `arcade_a`, `arcade_b`, `arcade_start`. Trackball/aiming games (`Crawler`, `Sky Shield`) must support **both** 1:1 swept Mouse input (via `ArcadeCabinet.handle_mouse_input`) and snappy Gamepad/Keyboard movement.
- **Gameplay Authenticity & Evolution ("Stage 1 Classic, Stage 2+ Pico Evolution"):** Stage 1 of every cartridge should play with pure, immediately recognizable classic arcade parity (avoid unauthentic abilities like a Space Invaders speed dash that break original tension). Introduce novel Pico Arcade enemies, power-ups, and twists starting on **Stage / Wave 2+**.

## 4. Branding, Saves & Verification
- **Original Cartridge Names:** All 18 cartridge titles must remain original & trademark-safe; keep real arcade history inside each cartridge's Info Modal `"history"` field.
- **Preserve Save IDs:** Never rename existing `GAME_ID` keys (`pong`, `asteroids`, `breakout`, `snake`, `invaders`, `pakku`, `crawler`) in `user://arcade_save.json` so player profiles and high scores never break.
- **GDScript Hygiene & Verification:**
  - Never use untyped array ternaries (`[a] if cond else [b]`) when assigning to typed arrays (`Array[Color]`).
  - Avoid integer division warnings (`COLS / 2`) and shadowed built-ins (`ord`).
  - Always verify modified scenes with:
    `& "$env:LOCALAPPDATA\Programs\Godot\Godot_v4.7.2-stable_win64.exe" --headless --debug --path "." <scene> --quit-after 10`
- **Marketing Assets & Auto-Screenshots:**
  - Store cover art and screenshots in `marketing/` (which contains `.gdignore` so Godot never imports them into game builds).
  - Keep `README.md` (the `Playable Cartridges (N / 18)` count, titles, scales, and summaries) in sync whenever a new cartridge becomes playable or is rebranded.
  - **itch.io Listing Sync:** Whenever `README.md` is updated with new/rebranded playable cartridges, remind/ask the user if they want to launch a browser session to update the live itch.io game listing (`https://jordanblakey.itch.io/pico-arcade` — tagline, playable game list, and fresh screenshots/cover).
  - To refresh screenshots of the Profile Menu, Hub, Info Modal, and every playable cartridge + Pause Menu, run `.\marketing\capture.ps1` (uses windowed Godot `--script marketing/capture_screenshots.gd`, NOT `--headless`, because `--headless` uses the dummy renderer and cannot capture GPU frames). It dynamically reads `hub/arcade_hub.gd`'s `CATALOG`, so new cartridges are captured automatically.
