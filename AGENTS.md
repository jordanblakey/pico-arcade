# Pico Arcade — Agent & Design Standards

Authoritative standards for building, styling, and verifying **Pico Arcade** cartridges in Godot 4 (`4.7.2+`) and GDScript.

## 1. Visual Standard (Retro Arcade Aesthetic)
- **Native Resolution & Aspect Ratio:** True **`320×240` (4:3)** rendered inside a `SubViewport` (`canvas_item_default_texture_filter = 0` Nearest) and displayed via a `TextureRect` (`800×600`, `texture_filter = 1` Nearest) inside `shared/arcade_cabinet.tscn`.
- **Palette:** Strict **PICO-8 16-color palette** (`res://shared/pico8.gd`), **100% opaque**, **zero alpha blending**, **zero gradients**.
- **Particles & FX:** Discrete palette-stepped pixel bursts (`shared/pixel_burst.gd` or inline 2×2 → 1×1 sparks).
- **Typography:** 1-bit pixel font **Silkscreen** (`res://shared/fonts/Silkscreen-Regular.ttf`, `antialiasing=0`), strictly at integer multiples of `8px` (`8px` body/HUD, `16px` headers/banners). Never use Unicode arrows (`←/→/↑`) that render as tofu in WebGL — use ASCII (`LEFT/RIGHT`, `UP`). In custom `_draw()` calls, always use `control.get_theme_default_font()` (never `ThemeDB.fallback_font`, which renders blurry anti-aliased OpenSans at 8px).
- **Pixel-Exact Small Glyphs:** For tiny symmetric sprites/reticles (e.g., `5×5` target `X`), draw integer-snapped `1×1` `draw_rect()` pixels rather than diagonal `draw_line()` so rasterized size never wobbles at subpixel positions.
- **Overlaid Banners:** Wave/Stage/Ready announcements rendered over busy playfields must sit inside a solid `P8.BLACK` box with a crisp 1px palette border (white or accent color).
- **CRT Shader:** Desktop uses `shared/crt.gdshader` (with mipmap bloom); WebGL uses `shared/crt_web.gdshader` (no `filter_linear_mipmap` so Chrome WebGL2 stays locked at 60 FPS).

## 2. Audio Standard (Pico-POKEY + Per-Cartridge Musical Key)
- **Unified Sound Chip:** All SFX and jingles are synthesized procedurally in `shared/retro_sfx.gd` using **Pico-POKEY** hardware constraints:
  - **4 waveforms only (zero smooth sine waves):** `square`, `pulse25`, 5-bit LFSR metallic `poly5`, and 17-bit LFSR `noise17`.
  - **60Hz register stepping** (`TICK_HZ = 60.0`) on sweeps and envelopes.
  - **4-bit volume quantization** (`_q4()`, 16 discrete levels).
- **Harmonic Cohesion Rule:** Every cartridge has a **dedicated musical key/mode**. **Every sound inside that cartridge** — including gameplay SFX, bounces, enemy cues, **Extra Life**, **Wave/Stage Clear**, and death jingles — **must be tuned to that cartridge's key/scale** and played with **`0.0` pitch jitter** so pitched notes stay dead-on in 12-TET. Prefer **fast scale-locked micro-arpeggios** (15–60ms per step via `RetroSFX.build_scale()`) over unquantized pitch sweeps so even zaps and thumps stay harmonically pure. `RetroSFX.add_jingle()` supports `-1.0` tie/hold steps and an optional 3rd `harmony` voice.
- **Register Every Cartridge in `shared/catalog.gd` (`ArcadeCatalog`):** Add a single entry (`id`, `title`, `year`, `scene`, `icon`, `color`, `scale_root`, `scale_intervals`, `history`) in `shared/catalog.gd` — the Hub, `ArcadeAudio` (podium & Game Over jingles), `DemoManager` (Attract Mode rotation), and `capture_screenshots.gd` all read from `ArcadeCatalog` automatically.
- **Current Scale Map:**
  - `Brickout` — C Major (`C4` paddle, `G4` side walls, `C5–C6` brick rows, `C6` top wall)
  - `Space Rocks` — A Minor (`A2↔C3` minor-3rd heartbeat, `A2/C3/E3` triad rocks, `A6→E5` laser, `A1` thrust, `A4-C5-E5-A5` extra life)
  - `Pakku` — C Major / Mixolydian
  - `Astro Intruders` — C Phrygian (`F2-Eb2-Db2-C2` accelerating march)
  - `Slither` — F Lydian
  - `Crawler` — G Diminished / POKEY percussive
  - `Toady` — D Major Pentatonic
  - `Sky Shield` — F♯ Harmonic Minor
  - `Zalaxa` — B♭ Hirajoshi (Japanese Pentatonic)
  - `Moon Drop` — D Dorian
  - `Vortex` — E Whole-Tone
  - `Star Guard` — F Minor
  - `Tetromino` — A Harmonic Minor
  - `Tank Duel` — G Mixolydian
  - `Blastman` — B♭ Major
  - `Robo Rampage` — C Blues
  - `Line Cut` — C Octatonic (Half-Whole Diminished).

## 3. Shared Wrapper, HUD & Controls
- **Use `shared/arcade_cabinet.tscn` + `ArcadeWorld`:** New cartridges should inherit `shared/arcade_cabinet.tscn` (`extends ArcadeCabinet`) + `shared/arcade_world.gd` (`extends ArcadeWorld`) and call `mount_world(...)` instead of duplicating `SubViewport` / `RetroSFX` / `ControlsLabel` / HUD boilerplate.
- **Unified Score Formatting:** Every HUD, shared Game Over modal, and Hub Top-3 leaderboard uses **`SCORE %06d`** and **`HI %06d`** (6 digits everywhere; never `BEST` or `SC`).
- **Shared Modals & Debug Submenu:** All games emit `game_over_triggered(score, best, rank)` and delegate to `ArcadeManager.show_game_over(...)` (inline Gold/Silver/Bronze medals + `#1 Gold` celebration + scale-matched jingles) and the shared Pause Menu (SFX Volume/Mute + debug-only scrollable 2-column `DEBUG MENU >`). Implement `debug_jump_stage(delta: int)` on every multi-stage cartridge world so `STAGE +1` / `STAGE -1` work automatically.
- **Title Screen & 60 FPS Attract Mode Demos:** Cold boot opens `hub/title_overlay.gd` (`PRESS START → Select Profile → Hub`). Idle menus return to the Title Screen after 15s (never while in-game or paused), then rotate recorded 8s 60 FPS demos (`demos/<id>_0..2.png` + `.ogg`) sequentially from a random start index. Record new demos via `DEBUG MENU > RECORD 8s DEMO` (saves 3 WebGL2-safe `3200×3840` PNGs + auto-encoded 22kHz mono `.ogg` via `ffmpeg` on a background thread).
- **Universal Controls & SubViewport Input:** Use `arcade_up/down/left/right`, `arcade_a`, `arcade_b`, `arcade_start` (and always use `physical_keycode` / `Input.is_physical_key_pressed()` — never logical `.keycode` or `is_key_pressed()` — so `WASD` works on every keyboard layout). Nodes inside a `SubViewport` do **not** receive `_unhandled_input()` from the root window — always poll `Input.is_action_just_pressed()` in `_process()`. Trackball/aiming games (`Crawler`, `Sky Shield`) must support **both** 1:1 swept Mouse input (via `ArcadeCabinet.handle_mouse_input`) and snappy Gamepad/Keyboard movement.
- **Gameplay Authenticity & Evolution ("Stage 1 Classic, Stage 2+ Pico Evolution"):** Stage 1 of every cartridge should play with pure, immediately recognizable classic arcade parity (avoid unauthentic abilities like a Space Invaders speed dash that break original tension). Introduce novel Pico Arcade enemies, power-ups, and twists starting on **Stage / Wave 2+**.
- **Tasteful UX & Readability Upgrades:** Always feel free to improve clarity and feel over the 1970s/80s originals where it makes the game objectively fairer and sharper — e.g., high-contrast color/shape coding between player and enemy projectiles (like Space Rocks' bright green UFO plasma bolts vs. pink player lasers), input buffering, pre-turn cornering, and clear visual telegraphs (like Toady's 4-stage diving turtle bubbles).

## 4. Branding, Saves & Verification
- **Original Cartridge Names:** All 18 cartridge titles must remain original & trademark-safe; keep real arcade history inside each cartridge's Info Modal `"history"` field.
- **Preserve Save IDs & User-Owned Pong:** Never rename existing `GAME_ID` keys (`pong`, `asteroids`, `breakout`, `snake`, `invaders`, `pakku`, `crawler`, `toady`, `skyshield`, `xalaga`, `moondrop`, `vortex`, `starguard`, `tetromino`, `tankduel`, `blastman`, `barrelrun`, `linecut`) in `user://arcade_save.json` so player profiles and high scores never break. Keep `games/ping/` in **coach mode only** (the user is hand-coding Ping to learn GDScript — do not rewrite it unless asked).
- **GDScript & WebGL Hygiene:**
  - Never use untyped array ternaries (`[a] if cond else [b]`) when assigning to typed arrays (`Array[Color]`).
  - Avoid integer division warnings (`COLS / 2`) and shadowed built-ins (`ord`).
  - Never gate visual/playback timers exclusively on `AudioStreamPlayer.get_playback_position()` — on WebGL before the user's first click, the browser `AudioContext` is suspended and playback position stays pinned at `0.0`. Always advance via `delta` and only sync to audio when `audio_t > 0.05`.
  - Always verify modified scenes with:
    `& "$env:LOCALAPPDATA\Programs\Godot\Godot_v4.7.2-stable_win64.exe" --headless --debug --path "." --quit`
- **Marketing Assets & Auto-Screenshots:**
  - Store cover art and screenshots in `marketing/` (which contains `.gdignore` so Godot never imports them into game builds).
  - Keep `README.md` (the `Playable Cartridges (N / 18)` count, titles, scales, and summaries) in sync whenever a new cartridge becomes playable or is rebranded.
  - **itch.io Listing Sync:** Whenever `README.md` is updated with new/rebranded playable cartridges, remind/ask the user if they want to launch a browser session to update the live itch.io game listing (`https://jordanblakey.itch.io/pico-arcade` — tagline, playable game list, and fresh screenshots/cover).
  - To refresh screenshots of the Profile Menu, Hub, Info Modal, and every playable cartridge + Pause Menu, run `.\marketing\capture.ps1` (uses windowed Godot `--script marketing/capture_screenshots.gd`, NOT `--headless`, because `--headless` uses the dummy renderer and cannot capture GPU frames). It dynamically reads `hub/arcade_hub.gd`'s `CATALOG`, so new cartridges are captured automatically.
