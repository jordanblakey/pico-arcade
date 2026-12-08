# Pico Arcade — Roadmap & Backlog

*(For project architecture, visual/audio standards, scale map, and dev workflow, see `AGENTS.md`.)*

## Triage
- [] We can write CI smoke tests that do this phase 3 regularly right?
- [] Make sure all buttons have ui sfx 
- [] Give me a detailed tour of the codebase and quiz me on it. The goal is for me to understand well how the project is structured and to learn about how to structure a Godot game well.
- [] Add in game credit/license screen, this can be tucked into option menu with sfx and fullscreen mode.
- [] Add a borderless fullscreen mode for desktop.
- [] Add on-screen touch controls for web that become visible on touch input detected. D-pad and 2 face buttons and start.
- [] Create todos from 3. Store Assets section from your previous response.
- 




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
  - [x] `PAKKU`: Redesigned into original Cyber-Chomper (orange crest fin + blue visor eye) and Hover-Drone chasers (hex chassis + antenna + thruster sparks, no scalloped bedsheet hem).
  - [x] `ASTRO INTRUDERS`: Replaced all 3 alien tiers + UFO with original 1-bit Pico Arcade sci-fi silhouettes (Diamond Star-Drone, Swept-Wing Plasma Mantis, Armored Mech-Beetle).
  - [x] `BARREL RUN`: Redesigned into Hardhat Engineer (yellow hardhat + green jumpsuit), Industrial Demolition Mech boss, and captured Mini Astro-Bot (`SOS!`).
- **Stage 2+ Pico Evolution Ideas to Prototype:**
  - `SPACE ROCKS`: Rechargeable energy shield or linked killer-satellite pods (Wave 2+)
  - `ASTRO INTRUDERS`: Color-match combo chains, shield-repair UFO drops, or splitting invaders (Wave 2+)
  - `PAKKU`: Rotating maze layouts or wandering bonus fruit (Stage 2+)
  - `CRAWLER`: Explosive DDT toadstools & novel Stage 2+ critters
  - `BLASTMAN`: Bomb Kick, chain-blast multipliers, or sudden-death hurry-up pressure
  - `BARREL RUN`: Rotating classic stage gimmicks (conveyors, elevators, rivets)
- improve spritework in sky shield

---

## Plan #2 — Additional 2-Player / Shared Cross-Cabinet Language
- [x] **Tank Duel — 2P Local Versus**: Enabled via pre-match mode selector in `games/tankduel/tankduel_world.gd` (`1P ARCADE` vs `2P LOCAL VERSUS`: shared keyboard `WASD+Space` / `Arrows+Enter` OR 2 Gamepads).
- [x] **Shared Fast-Forward / Turbo Language**: Unified 2px rainbow screen border + scale-locked tape-deck whir SFX across `Blastman` and `Slither` (and reusable via `ArcadeWorld`).
- [ ] **Slither — Blockade Mode (1976 Roots):** Pure territorial wall-boxing (no pickups, ever-growing trails like *Blockade* / Light Cycles), playable 1P vs CPU or 2P Local.
- [ ] **More Shared Cross-Cabinet Intuition**: Audit other cabinets for shared visual/audio cues (e.g., invulnerability flash cadence, low-time/panic tempo cues, power-up pickup chimes, smart-bomb/screen-clear flash).

---

## Plan #3 — Steam Release Prep
- [x] Proprietary `LICENSE` (All Rights Reserved), `THIRD_PARTY_LICENSES.md` (Godot MIT + Silkscreen OFL), and in-game title screen copyright notice
- [x] Align internal folder/file names to in-game cabinet names (`pong`→`ping`, `breakout`→`brickout`, `snake`→`slither`, `invaders`→`astrointruders`, `asteroids`→`spacerocks`, `xalaga`→`zalaxa`) while preserving existing save-file `GAME_ID` keys
- [ ] get app id, upload store page, setup push to steam, set price
- [ ] Achievements / Trophy cabinet per game (e.g., Bronze / Silver / Gold score milestones & challenge feats)
- [ ] Steam Deck controller verification & native Steam build/packaging
- [ ] Store page capsule art, trailer (from Attract Mode footage), and playtest pass across all 18 cabinets

---

## TODO
- [ ] **Shared Screen-Shake / Hit-Juice Utility**: `ArcadeWorld.apply_shake_transform()` is the reusable integer-pixel whole-screen shake hook for impacts, deaths, and power-ups across cabinets. Keep gameplay-local sprite shake (Pakku's 1px apple/Kid consume shake) separate from the global screen transform.
- [ ] **Pakku Eat FX**: Sustain a 1-pixel integer character shake while eating pellets; keep munch particles as one pellet-color PICO-8 dot (`P8.PEACH`) with small radius, no scaling, and no alpha blending.
