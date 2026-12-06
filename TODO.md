# Pico Arcade — Roadmap & Backlog

*(For project architecture, visual/audio standards, scale map, and dev workflow, see `AGENTS.md`.)*

## Up Next
- [ ] Add a ~1.5–2.0s delay before showing the Game Over modal & playing its chime/fanfare (`shared/arcade_manager.gd`) so final death/explosion SFX finish cleanly without overlapping
- [ ] **Gamepad compatibility pass** (PS5 DualSense + generic USB/DirectInput controllers): Switch & Xbox Series X work, but PS5 DualSense had no inputs and a generic gamepad had working sticks/D-Pad with non-working face buttons — investigate SDL2 controller GUID mappings, `Input.add_joy_mapping()`, device-index handling (`device = -1`), and Web Gamepad API button mapping
- [ ] Record 8-second Attract Mode demos (`DEBUG MENU > RECORD 8s DEMO`) for the remaining cartridges once built (plus `PING` once retrofitted)
- [ ] Gamepad input icons (pixel A / B / D-Pad glyphs in HUD hints & Pause Menu)
- [ ] **Crawler sprite art pass** (`games/crawler/crawler_world.gd`) — *ties into Plan #1 original character design (no need to copy Centipede's exact critters!)*:
  - Redesign player blaster (currently looks like a bottle of milk — give it an original crisp 1-bit pixel turret / bug-bot silhouette)
  - Redesign the mushroom-dropper ("Flea") into a clear, original pixel creature (e.g., floating spore pod / diving beetle)
  - Redesign the mushroom-poisoner ("Scorpion") into a clear, original pixel creature (e.g., blight wasp / venom bug)
  - *(Mushrooms are good as-is)*

---

## Mid-Project Refactor Pass (Scaling Past 18 Cartridges)
- [ ] **Single-source Cartridge Registry (`shared/catalog.gd`):** Consolidate cartridge metadata (`id`, `title`, `year`, `scene`, `scale`, `color`, `controls`, `history`) in one place so `ArcadeHub`, `ArcadeManager` (`GAME_SCALES` + attract demos), and `capture_screenshots.gd` stay automatically in sync.
- [ ] **Split `shared/arcade_manager.gd` (~1,400 lines):** Extract focused child helpers (`shared/demo_manager.gd` for 60 FPS demo recording/playback, `shared/arcade_audio.gd` for console SFX & scale-matched jingles) to keep each script modular and ~250–350 lines.
- [ ] **Shared `ArcadeWorld` Base Class (`shared/arcade_world.gd`):** Unify `score`/`best_score`/`lives`/`stage`, `SCORE %06d` / `HI %06d` HUD rendering, boxed `STAGE X` banners, `debug_jump_stage()`, and the delayed Game Over trigger across new cartridges.
- [ ] *(Optional)* Migrate early cartridges (#2–#6: `Space Rocks`, `Brickout`, `Slither`, `Astro Intruders`, `Pakku`) onto `shared/arcade_cabinet.tscn` to remove legacy `SubViewport` wrapper duplication.

---

## Plan #1 — Visual Distinctiveness & Post-Parity "Pico Twists" (Steam Readiness)
Goal: Every cartridge achieves authentic classic parity first, then gets unmistakable **Pico Arcade** visual character + a signature gameplay twist (either baked-in or as an unlockable **Remix Mode**).

- **Sprite & Trade-Dress Pass (make sprites unmistakably ours):**
  - `PAKKU`: Give Pakku a signature cute pixel visor/eyes or ear-fin silhouette + distinct Pico-styled chaser sprites (instead of 1:1 Pac-Man pie-slice + ghosts).
  - `ASTRO INTRUDERS`: Custom PICO-8 alien silhouettes (keep the 3-tier 1-bit charm, distinct from Taito's exact 1978 bitmaps).
  - `SPACE ROCKS` / `BRICKOUT` / `SLITHER` / `CRAWLER`: Already visually distinct in PICO-8!
- **Post-Parity Pico Twists (Decided — "Stage 1 Classic, Stage 2+ Pico Evolution"):**
  - **Stage 1** of every cartridge plays with pure, immediately recognizable classic arcade parity (instant muscle memory, zero tutorial friction).
  - **Stage 2+** progressively introduces original **Pico Arcade** enemies, power-ups, and mechanics (e.g., Brickout's armored bricks on Stage 2+, Space Rocks' small aimed saucers on Wave 2+, Crawler's original critters & chain-reaction mushrooms on Wave 2+).
  - Candidate Stage 2+ twists still to explore:
    - `PING`: Curveball spin / power-up arena modifiers
    - `SPACE ROCKS`: Gravity-well anomalies or mega-boulder boss waves
    - `ASTRO INTRUDERS`: Shield-repair UFO drops or diving squadrons (Wave 2+)
    - `PAKKU`: Warp-maze phase shift or bonus twist items (Stage 2+)
    - `CRAWLER`: Novel original enemies, power-ups, and chain-reaction toxic mushrooms (Wave 2+)

---

## Plan #5 — 2-Player Cartridges (`PING`, `TANK DUEL`, & `SLITHER: BLOCKADE`)
Goal: Keep 2-player couch rivalries awesome while making every cartridge fun solo (and Steam Deck friendly).

- **Shared 1P / 2P Pre-Match Selector:**
  - Quick `320×240` PICO-8 overlay on launch: `1P VS CPU (EASY / NORMAL / HARD)` vs `2P LOCAL`.
- **Slither — Blockade Mode (1976 Roots):**
  - Second mode inside `Slither`: pure territorial wall-boxing (no pickups, ever-growing trails like 1976 Gremlin *Blockade* / Go / Light Cycles), playable 1P vs CPU or 2P Local.
- **Ping (User hand-coded!):**
  - Retrofit to `shared/arcade_cabinet.tscn` (`320×240` 4:3 PICO-8).
  - Add center dashed net, 1st-to-11 (or 7) score tally, ball speed ramp, and reactive CPU paddle AI with slight prediction error so it feels beatable & fun.
  - Decide leaderboard scoring for 1P mode (e.g., rally streak / Endless Survival mode vs match score).
- **Tank Duel:**
  - Single-screen ricochet arena with 3 map layouts, CPU tank AI (line-of-sight + bounce shots), and 2P local (`WASD`+`Space` / `Arrows`+`Enter` or 2 gamepads).
