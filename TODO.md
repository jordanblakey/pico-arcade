# Pico Arcade — Roadmap & Planning

## Completed
- [x] Replace trademarked cartridge names with original 18-cart Pico Arcade lineup (`PING`, `SPACE ROCKS`, `BRICKOUT`, `SLITHER`, `ASTRO INTRUDERS`, `PAKKU`, `CRAWLER`, `TOADY`, `SKY SHIELD`, `XALAXA`, `MOON DROP`, `VORTEX`, `STAR GUARD`, `TETROMINO`, `TANK DUEL`, `BLASTMAN`, `BARREL RUN`, `LINE CUT`)
- [x] Add SFX Volume / Mute toggle in shared Pause Menu (`shared/arcade_manager.gd`)
- [x] Extract shared `320×240` `ArcadeCabinet` wrapper (`shared/arcade_cabinet.tscn`) with built-in mouse coordinate forwarding
- [x] Build **Crawler** (Game #7) with dual Mouse (trackball) + Gamepad/Keyboard support
- [x] Unify audio on the **Pico-POKEY** fantasy sound chip (4 waveforms, 60Hz stepping, 4-bit volume) with a dedicated **musical key per cartridge** (`Brickout` = C Major, `Space Rocks` = A Minor, `Astro Intruders` = C Minor, `Pakku` = C Major)

## Up Next
- [ ] Gamepad input icons (pixel A / B / D-Pad glyphs in HUD hints & Pause Menu)

---

## Audio Identity — Pico-POKEY Scale Map (One Mode / Scale per Cartridge)
- `BRICKOUT` — **C Major** *(done)*
- `SPACE ROCKS` — **A Minor** *(done)*
- `PAKKU` — **C Major / Mixolydian** *(done)*
- `ASTRO INTRUDERS` — **C Phrygian**
- `SLITHER` — **F Lydian**
- `CRAWLER` — **G Diminished**
- `TOADY` — **D Major Pentatonic**
- `XALAXA` — **B♭ Hirajoshi (Japanese Pentatonic)**
- `VORTEX` — **E Whole-Tone**
- `MOON DROP` — **D Dorian**
- `SKY SHIELD` — **F♯ Harmonic Minor**
- `LINE CUT` — **Octatonic / Chromatic**

---

## Plan #1 — Visual Distinctiveness & Post-Parity "Pico Twists" (Steam Readiness)
Goal: Every cartridge achieves authentic classic parity first, then gets unmistakable **Pico Arcade** visual character + a signature gameplay twist (either baked-in or as an unlockable **Remix Mode**).

- **Sprite & Trade-Dress Pass (make sprites unmistakably ours):**
  - `PAKKU`: Give Pakku a signature cute pixel visor/eyes or ear-fin silhouette + distinct Pico-styled chaser sprites (instead of 1:1 Pac-Man pie-slice + ghosts).
  - `ASTRO INTRUDERS`: Custom PICO-8 alien silhouettes (keep the 3-tier 1-bit charm, distinct from Taito's exact 1978 bitmaps).
  - `SPACE ROCKS` / `BRICKOUT` / `SLITHER` / `CRAWLER`: Already visually distinct in PICO-8!
- **Post-Parity Pico Twists (decisions needed):**
  - Should twists live as an **unlockable Remix Mode** (keep Classic Mode 100% pure, unlock Remix on Bronze/Silver/Gold) OR be **baked into the base game** (like Brickout's power-ups & Slither's Turbo)?
  - Candidate twists per playable cart:
    - `PING`: Curveball spin / power-up arena modifiers
    - `SPACE ROCKS`: Gravity-well anomalies or mega-boulder boss waves
    - `BRICKOUT`: Already has Arkanoid power-ups (`W`, `3`, `+`)
    - `SLITHER`: Already has Turbo `+50%` & Golden Apples
    - `ASTRO INTRUDERS`: Shield-repair UFO drops or diving squadrons
    - `PAKKU`: Warp-maze phase shift or dash-chomp cooldown
    - `CRAWLER`: Chain-reaction toxic mushrooms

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
