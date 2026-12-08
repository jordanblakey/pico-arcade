# Pico Arcade — Roadmap & Backlog

*(For project architecture, visual/audio standards, scale map, and dev workflow, see `AGENTS.md`.)*

## Triage - synth and remove overlaps with existing items

2. Upload & Verify Your Windows Build
[x] Run your local SteamPipe upload: Local SteamPipe deployment is working from `publish.ps1 -SteamOnly`; build uploads are versioned automatically.

[x] Set the build live on public: SteamPipe assigns the uploaded build to the public branch automatically.

[x] Play through Steam for 5 minutes: Verified the live Steam build launches and is playable from the Steam library.

3. Complete Store Presence & Community Visuals
Store Capsules (Graphical Assets): Upload the 4 required Store capsules (920×430 Header, 462×174 Small, 1232×706 Main, 748×896 Vertical).

Library Assets (Graphical Assets): Upload the 4 required Library assets (600×900 Capsule, 920×430 Header, 3840×1240 Hero, transparent PNG Logo).

Gameplay Screenshots (Graphical Assets): Upload at least 5 gameplay screenshots (from marketing/screenshots/) and mark them suitable for all ages.

Gameplay Trailer (Trailers): Upload a 1080p .mp4 gameplay trailer (30 or 60 fps, 5,000+ Kbps).

Community Icons (App Data Admin): Upload your App Icon and Shortcut Icon (icon.png).

4. Valve Review & Release Timeline
Submit Store Page & Build for Review: Once both checklists on Pico Arcade App Admin are green, submit your Store Page (2–3 business days review) and Game Build (up to 14 business days review) from the Store Page Publish tab and App Admin.

"Coming Soon" & Release: After approval, publish your Coming Soon store page (must stay visible as Coming Soon for at least 2 weeks, and at least 21 days after purchasing the app credit) before switching the App Release State from Unavailable to Released on your target launch date.

## Release Path — Steam

### Store Page
- [ ] **Steamworks setup:** Create the app and configure its store presence, release details, pricing, packages, and build depots. Submit the Coming Soon page and required store information for review.
- [ ] **Store assets:** Create the four capsule variants using current Steamworks specifications; select 8–10 representative screenshots; cut a 30–45 second trailer from the 18 cabinet attract demos. Reuse the trailer and selected images on itch.io.
- [x] **In-game credits and licenses:** Added a shared Options submenu with SFX volume and a scrollable Credits / Licenses view; Windows and Web export presets include `LICENSE` and `THIRD_PARTY_LICENSES.md`.

### Build and Verification
- [ ] **Release packaging and saves:** Prepare the Windows build and Steam depots; verify first launch, save location, and Steam Cloud sync across desktop and Steam Deck.
- [x] **SteamPipe setup:** Configure the SteamPipe app build scripts, Windows depot, public branch upload flow, and repeatable local deployment command.
- [ ] **Controller and Steam Deck pass:** Controller navigation, gameplay, pause/resume, retry, and quit flows have been manually tested across all 18 cabinets with multiple controllers. Verify readable 1280×800 rendering and stable 60 FPS on Steam Deck.
- [x] **Automated smoke checks:** CI validates Godot startup, loads every catalog scene, and exercises shared A/B/START input, pause/resume, and return-to-hub behavior across all cabinets. Full gameplay and physical controller testing remain manual.
- [ ] **Release playtest:** Run a final start-to-game-over pass across all cabinets on the packaged build; check input focus, audio, fullscreen/window behavior, saves, and pause/retry transitions.

### Post-Launch Stretch
- [ ] **Steam achievements:** Define a small, achievable set before integrating Steamworks, such as a score milestone for each cabinet plus a few cross-cabinet challenges. Avoid making achievements a release blocker.

## Cross-Cabinet Polish
- [ ] **UI sound coverage:** Audit menus and dialogs for consistent select, confirm, back, and disabled feedback across keyboard, controller, and mouse. Prevent held inputs from repeating one-shot sounds excessively.
- [ ] **Shared screen-shake / hit-juice utility:** `ArcadeWorld` already has an integer-pixel shake transform and timer state, but no public trigger method. Add a small API to start shake, document how each world advances the shared timer, then opt cabinets into brief shake for impacts, deaths, or major pickups. Keep it off by default and separate from character-local animation; Pakku's eating feedback must not shake the screen.
- [ ] **Shared feedback audit:** Compare invulnerability flashes, low-time cues, power-up pickups, smart bombs, and screen clears across cabinets. Reuse cues where they communicate the same event, while preserving each cabinet's musical scale and visual palette.
- [x] **Pakku eat feedback:** The apple / Hungry Kid gets a subtle, occasional 1px vertical twitch while consuming. Small, fixed 1px `P8.PEACH` crumbs emit only when a pellet or power pellet is eaten; no continuous power-up spray or screen shake.

## Future Cabinet Content

### Stage 2+ Ideas
- [ ] **Space Rocks:** Prototype a rechargeable energy shield or linked killer-satellite pods for Wave 2+.
- [ ] **Astro Intruders:** Prototype color-match combo chains, shield-repair UFO drops, or splitting invaders for Wave 2+.
- [ ] **Pakku:** Prototype rotating maze layouts or wandering bonus fruit for Stage 2+.
- [ ] **Crawler:** Prototype explosive DDT toadstools and original Stage 2+ critters.
- [ ] **Blastman:** Prototype bomb kicking, chain-blast multipliers, or sudden-death hurry-up pressure.
- [ ] **Barrel Run:** Prototype rotating stage gimmicks such as conveyors, elevators, or gear-driven hazards.
- [ ] **Sky Shield:** Refine the spritework while preserving the existing palette, pixel scale, and mouse/gamepad aiming readability.

### Modes
- [ ] **Slither — Blockade mode:** Add a pure territorial wall-boxing mode with no pickups and ever-growing trails, playable solo against CPU or as local two-player.

## Later Platform and Learning Tasks
- [ ] **Web touch controls:** Show touch controls after touch input is detected; provide a D-pad, A/B, and Start with thumb-sized targets and layout checks on narrow mobile screens. Keep controls hidden for mouse/keyboard users.
- [ ] **Borderless fullscreen:** Persistent desktop toggle is available in Options and shares behavior with F11; Windows menu/F11 behavior is verified, but window restoration and Steam Deck behavior remain open.
- [ ] **Codebase tour:** Walk through project structure and core Godot patterns as a guided tour, with short questions to check understanding.

## Completed Milestones
- [x] **All 18 / 18 playable cabinets** built on the unified `320×240` PICO-8 `ArcadeCabinet` + `ArcadeWorld` stack (`Ping`, `Brickout`, `Slither`, `Tank Duel`, `Astro Intruders`, `Space Rocks`, `Moon Drop`, `Pakku`, `Sky Shield`, `Crawler`, `Toady`, `Zalaxa`, `Vortex`, `Star Guard`, `Barrel Run`, `Line Cut`, `Blastman`, `Tetromino`).
- [x] **18 / 18 attract-mode demos** recorded as `demos/<id>_0..2.png` plus `.ogg` audio.
- [x] **Ping 1P/2P upgrade:** 1P vs CPU (Easy/Normal/Hard, smash and fake-out curveballs) plus local 2P (keyboard and two-gamepad support).
- [x] **Marketing refresh:** Captured updated screenshots for all 18 cabinets and synced the itch.io listing with the complete roster.
- [x] **Commercial licensing:** Added the proprietary `LICENSE`, `THIRD_PARTY_LICENSES.md`, and in-game title-screen copyright notice.
- [x] **Internal naming alignment:** Renamed game folders/files to match cabinet names while preserving existing save-file `GAME_ID` keys.
- [x] **Pakku trade-dress redesign:** Fruit hero, junk-food chasers, and Hungry Kid power-up.
- [x] **Astro Intruders trade-dress redesign:** Original 1-bit Diamond Star-Drone, Swept-Wing Plasma Mantis, and Armored Mech-Beetle silhouettes.
- [x] **Barrel Run trade-dress redesign:** Hardhat Engineer, Industrial Demolition Mech, wrench, and rolling gears.
- [x] **Tank Duel — local 2P:** Pre-match selector for 1P Arcade or 2P Local Versus, using shared keyboard controls or two gamepads.
- [x] **Shared fast-forward / turbo feedback:** Reusable rainbow frame and scale-locked tape-deck whir used by Blastman and Slither.
