# Pico Arcade — Agent & Design Standards

Authoritative standards for building, styling, and verifying **Pico Arcade** cartridges in Godot 4 (`4.7.2+`) and GDScript.

## 1. Visual Standard (Retro Arcade Aesthetic)
- **Native Resolution & Aspect Ratio:** True **`320×240` (4:3)** rendered inside a `SubViewport` (`canvas_item_default_texture_filter = 0` Nearest) and displayed via a `TextureRect` (`800×600`, `texture_filter = 1` Nearest) inside `shared/arcade_cabinet.tscn`.
- **Palette:** Use the **PICO-8 16-color palette** (`res://shared/pico8.gd`) for gameplay art. Keep playfield pixels opaque and discrete by default; intentional exceptions include the CRT shader, cabinet/UI overlays, and effects such as Space Rocks' vector trail.
- **Particles & FX:** Prefer discrete, palette-stepped pixel effects where they fit the game's art style.
- **Typography:** Use the 1-bit **Silkscreen** font (`res://shared/fonts/Silkscreen-Regular.ttf`, `antialiasing=0`) for in-world text, commonly at `8px` for HUD/body and `16px` for headers. Keep pixel-font sizes on 8px increments where practical; cabinet UI outside the 320×240 viewport may use other sizes. Control-based custom drawing should use `get_theme_default_font()`; game-world drawing may use the explicit Silkscreen font. Avoid `ThemeDB.fallback_font` for small pixel text. Avoid Unicode arrows that may not render in WebGL; use readable alternatives such as `LEFT/RIGHT` or `UP`.
- **Pixel-Exact Small Glyphs:** Keep tiny pixel glyphs integer-aligned and choose drawing primitives that render consistently at native resolution.
- **Overlaid Banners:** Wave/Stage/Ready announcements rendered over busy playfields must sit inside a solid `P8.BLACK` box with a crisp 1px palette border (white or accent color).
- **CRT Shader:** Desktop uses `shared/crt.gdshader` (with mipmap bloom); WebGL uses `shared/crt_web.gdshader` (no `filter_linear_mipmap` so Chrome WebGL2 stays locked at 60 FPS).

## 2. Audio Standard (Pico-POKEY + Per-Cartridge Musical Key)
- **Unified Sound Chip:** Use the existing procedural, POKEY-inspired synth in `shared/retro_sfx.gd` for game SFX and jingles. Preserve its retro character and avoid smooth sine waves; synthesis details belong with the implementation.
- **Harmonic Cohesion:** Each cartridge's `scale_root` and `scale_intervals` live in the catalog. Keep intentional melodies and pitched cues compatible with that scale; use zero pitch jitter when notes must stay precise. Noise and percussion need not be pitched.
- **Register Every Cartridge in `shared/catalog.gd` (`ArcadeCatalog`):** Add one entry with `id`, `title`, `year`, `scene`, `icon`, `color`, `scale_root`, `scale_intervals`, and `history`. The Hub, `ArcadeAudio`, `DemoManager`, and screenshot capture use this catalog; the Hub's `CATALOG` constant is only an alias, not a separate registry.

## 3. Shared Wrapper, HUD & Controls
- **Shared Wrapper:** Prefer `shared/arcade_cabinet.tscn`, `ArcadeWorld`, and `mount_world(...)` for new cartridges to reuse viewport, audio, controls, and HUD behavior. Use a different structure when the game's needs justify it.
- **Unified Score Formatting:** Every HUD, shared Game Over modal, and Hub Top-3 leaderboard uses **`SCORE %06d`** and **`HI %06d`** (6 digits everywhere; never `BEST` or `SC`).
- **Shared Game Flows & Debugging:** Prefer the shared Game Over and Pause flows for consistency. Ensure a game reports its final score/rank through the shared interface; expose a stage-jump hook when a multi-stage game's mechanics support it.
- **Title Screen & Attract Mode:** Preserve the existing title/profile/hub flow and idle attract behavior. Do not interrupt active or paused gameplay when returning to menus or playing demos.
- **Universal Controls & SubViewport Input:** Prefer the `arcade_up/down/left/right`, `arcade_a`, `arcade_b`, and `arcade_start` actions. Bind keyboard actions with physical keycodes so `WASD` works across layouts. SubViewport worlds do not receive root-window `_unhandled_input()` directly: use the cabinet's event forwarding or poll `Input` actions when appropriate. Trackball/aiming games should support both mouse and Gamepad/Keyboard controls.
- **Gameplay Feel:** Favor clear, readable, fair controls and feedback. Treat historical gameplay as inspiration rather than a restriction when a change improves the experience.

## 4. Branding, Saves & Verification
- **Canonical Titles & IDs:** Use the titles in `ArcadeCatalog` as the current source of truth and keep historical inspirations in each entry's `history` field. Prefer lowercase title-slug IDs and matching `GAME_ID`/game-folder names. When a title or ID changes, migrate existing save data safely; keep old IDs only as explicit migration aliases. Follow the user's explicit naming direction if it differs from this convention.
- **GDScript & WebGL Hygiene:**
  - Prefer typed, warning-free GDScript; avoid unnecessary casts and shadowing built-in names.
  - Never gate visual/playback timers exclusively on `AudioStreamPlayer.get_playback_position()` — on WebGL before the user's first click, the browser `AudioContext` is suspended and playback position stays pinned at `0.0`. Always advance via `delta` and only sync to audio when `audio_t > 0.05`.
  - Run the smallest relevant Godot validation for the change; use the project's supported Godot version (4.7.2+).
