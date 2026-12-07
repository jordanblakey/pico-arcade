# Pico Arcade — Roadmap & Backlog

*(For project architecture, visual/audio standards, scale map, and dev workflow, see `AGENTS.md`.)*

## Completed Milestones
- [x] **All 18 / 18 Playable Cabinets** built on the unified `320×240` PICO-8 `ArcadeCabinet` + `ArcadeWorld` stack (`Ping`, `Brickout`, `Slither`, `Tank Duel`, `Astro Intruders`, `Space Rocks`, `Moon Drop`, `Pakku`, `Sky Shield`, `Crawler`, `Toady`, `Zalaxa`, `Vortex`, `Star Guard`, `Barrel Run`, `Line Cut`, `Blastman`, `Tetromino`)
- [x] **18 / 18 Attract Mode Demos** recorded (`demos/<id>_0..2.png` + `.ogg`)
- [x] **Ping 1P/2P Upgrade** — 1P vs CPU (Easy/Normal/Hard with smash & fake-out curveballs) + 2P Local (Keyboard & 2-Gamepad support)

---

## Up Next (Release & Polish)
- [x] Refresh marketing screenshots (`.\marketing\capture.ps1`) for all 18/18 cabinets
- [x] Sync live itch.io listing (`https://jordanblakey.itch.io/pico-arcade`) with 18/18 roster & fresh screenshots *(copy/tagline live; upload new screenshots in open Edit tab)*

---

## Plan #1 — Visual Distinctiveness & "Stage 2+ Pico Evolution" (Steam Readiness)
Goal: Every cabinet plays with immediate classic parity on Stage 1, then evolves with unmistakable **Pico Arcade** sprites and mechanics on Stage 2+.

- **Sprite & Trade-Dress Pass:**
  - `PAKKU`: Give Pakku a signature cute pixel visor/eyes or ear-fin silhouette + distinct Pico-styled chaser sprites (instead of 1:1 Pac-Man pie-slice + ghosts).
  - `ASTRO INTRUDERS`: Custom PICO-8 alien silhouettes (keep the 3-tier 1-bit charm, distinct from Taito's exact 1978 bitmaps).
- **Stage 2+ Pico Evolution Ideas to Prototype:**
  - `SPACE ROCKS`: Rechargeable energy shield or linked killer-satellite pods (Wave 2+)
  - `ASTRO INTRUDERS`: Color-match combo chains, shield-repair UFO drops, or splitting invaders (Wave 2+)
  - `PAKKU`: Rotating maze layouts or wandering bonus fruit (Stage 2+)
  - `CRAWLER`: Explosive DDT toadstools & novel Stage 2+ critters
  - `BLASTMAN`: Bomb Kick, chain-blast multipliers, or sudden-death hurry-up pressure
  - `BARREL RUN`: Rotating classic stage gimmicks (conveyors, elevators, rivets)

---

## Plan #2 — Additional 2-Player / Shared Cross-Cabinet Language
- [x] **Tank Duel — 2P Local Versus**: Already implemented in `games/tankduel/tankduel_world.gd` (WASD+Space / Arrows+Enter / 2 Gamepads; currently bypassed on launch by `_in_mode_select = false` for instant 1P — can re-enable mode selector anytime).
- [x] **Shared Fast-Forward / Turbo Language**: Unified 2px rainbow screen border + scale-locked tape-deck whir SFX across `Blastman` and `Slither` (and reusable via `ArcadeWorld`).
- [ ] **Slither — Blockade Mode (1976 Roots):** Pure territorial wall-boxing (no pickups, ever-growing trails like *Blockade* / Light Cycles), playable 1P vs CPU or 2P Local.
- [ ] **More Shared Cross-Cabinet Intuition**: Audit other cabinets for shared visual/audio cues (e.g., invulnerability flash cadence, low-time/panic tempo cues, power-up pickup chimes, smart-bomb/screen-clear flash).

---

## Plan #3 — Steam Release Prep
- [x] Proprietary `LICENSE` (All Rights Reserved), `THIRD_PARTY_LICENSES.md` (Godot MIT + Silkscreen OFL), and in-game title screen copyright notice
- [x] Align internal folder/file names to in-game cabinet names (`pong`→`ping`, `breakout`→`brickout`, `snake`→`slither`, `invaders`→`astrointruders`, `asteroids`→`spacerocks`, `xalaga`→`zalaxa`) while preserving existing save-file `GAME_ID` keys
- [ ] Achievements / Trophy cabinet per game (e.g., Bronze / Silver / Gold score milestones & challenge feats)
- [ ] Steam Deck controller verification & native Steam build/packaging
- [ ] Store page capsule art, trailer (from Attract Mode footage), and playtest pass across all 18 cabinets
