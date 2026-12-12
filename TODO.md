# Pico Arcade — Roadmap & Backlog

*(For project architecture, visual/audio standards, scale map, and dev workflow, see `AGENTS.md`.)*

## Release Path — Steam

### Store Page
- [x] **Marketing image palette pass:** Convert all marketing images to the PICO-8 palette; Google Flow is a good tool for this.

### Build and Verification
- [x] **Steamworks SDK setup:** Acquire/configure the Steamworks SDK and validate the Godot integration path before implementing Steam features.

### Post-Launch Stretch
- [ ] **Steam achievement rollout:** Publish `PLAY_ALL_GAMES` and debug-only `STEAM_SDK_TEST` in Steamworks, verify unlocks through the Steam client, archive the test achievement, then add score milestones and cross-cabinet challenges.

## Cross-Cabinet Polish
- [ ] **Shared feedback audit:** Compare invulnerability flashes, low-time cues, power-up pickups, smart bombs, and screen clears across cabinets. Reuse cues where they communicate the same event, while preserving each cabinet's musical scale and visual palette.

## Later Platform and Learning Tasks
- [ ] **Codebase tour:** Walk through project structure and core Godot patterns as a guided tour, with short questions to check understanding.
