# Pico Arcade — Roadmap & Backlog

*(For project architecture, visual/audio standards, scale map, and dev workflow, see `AGENTS.md`.)*

## Release Path — Steam

### Store Page
- [ ] **Steamworks setup:** Create the app and configure its store presence, release details, pricing, packages, and build depots. Submit the Coming Soon page and required store information for review.
- [ ] **Free Steam demo:** Consider releasing a small free Steam demo featuring three representative games, with a clear path to the full Pico Arcade collection.
- [ ] **Store assets:** Create the four capsule variants using current Steamworks specifications; select 8–10 representative screenshots; cut a 30–45 second trailer from the 18 cabinet attract demos. Reuse the trailer and selected images on itch.io. https://partner.steamgames.com/admin/game/edit/1503401?activetab=tab_graphicalassets

### Itch.io Release
- [ ] **Release model and payments:** Decide whether itch.io should host a free demo first or the full collection, then configure the chosen price, revenue share, payout, and payment details.

### Build and Verification
- [ ] **Release packaging and saves:** Prepare the Windows build and Steam depots; verify first launch, save location, and Steam Cloud sync across desktop and Steam Deck.

### Post-Launch Stretch
- [ ] **Steam achievements:** Define a small, achievable set before integrating Steamworks, such as a score milestone for each cabinet plus a few cross-cabinet challenges. Avoid making achievements a release blocker.

## Cross-Cabinet Polish
- [ ] **Shared screen-shake / hit-juice utility:** `ArcadeWorld` already has an integer-pixel shake transform and timer state, but no public trigger method. Add a small API to start shake, document how each world advances the shared timer, then opt cabinets into brief shake for impacts, deaths, or major pickups. Keep it off by default and separate from character-local animation; Pakku's eating feedback must not shake the screen.
- [ ] Generally add juice to games.
- [ ] **Shared feedback audit:** Compare invulnerability flashes, low-time cues, power-up pickups, smart bombs, and screen clears across cabinets. Reuse cues where they communicate the same event, while preserving each cabinet's musical scale and visual palette.

## Future Cabinet Content

### Stage 2+ Ideas
- [ ] **Space Rocks:** Prototype a rechargeable energy shield or linked killer-satellite pods for Wave 2+.
- [ ] **Astro Intruders:** Prototype color-match combo chains, shield-repair UFO drops, or splitting invaders for Wave 2+.
- [ ] **Pakku:** Prototype rotating maze layouts or wandering bonus fruit for Stage 2+.
- [ ] **Crawler:** Prototype explosive DDT toadstools and original Stage 2+ critters.
- [ ] **Fusefall:** Prototype bomb kicking, chain-blast multipliers, or sudden-death hurry-up pressure.
- [ ] **Robo Rampage:** Prototype rotating stage gimmicks such as conveyors, elevators, or gear-driven hazards.
- [ ] **Sky Shield:** Refine the spritework while preserving the existing palette, pixel scale, and mouse/gamepad aiming readability.

### Modes
- [ ] **Slither — Blockade mode:** Add a pure territorial wall-boxing mode with no pickups and ever-growing trails, playable solo against CPU or as local two-player.

## Later Platform and Learning Tasks
- [ ] **Codebase tour:** Walk through project structure and core Godot patterns as a guided tour, with short questions to check understanding.

