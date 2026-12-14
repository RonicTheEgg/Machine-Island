# Machine Island todo

- [x] pause menu
- [x] inventory, hotbar, item drop and pickup (singleplayer and multiplayer)
- [x] procedural island terrain, ocean, grass, trees, terrain collision
- [ ] tool functionality (equip)
- [ ] tree chop logic
- [ ] all raw resources
- [ ] stone spawning
- [ ] stone break logic
- [ ] stamina
- [ ] swimming + drowning (no stamina)
- [ ] currency
- [ ] gun functionality (future, not confirmed)
- [ ] zombie logic
- [ ] potions

## Fixes and cleanup
- [ ] Player model snaps when turning (smooth turning in `camera_component.gd` does not work yet)
- [ ] Guard `material_override` in the terrain `height` setter
- [ ] Sand color near the shoreline in the terrain shader
- [ ] Player bounds: stop walking out into the sea (ties into swimming)
- [ ] Clear `removed_level_items` on level change or reload
- [ ] Show the selected hotbar item in the player's hand (also sets up tools, weapons, building)
- [ ] Move inventory authority to the host before chests and trading

## Open design questions
- Core loop is not finalized.
- Camera: first-person or third-person (see `design.md`).
- Currency: how it is earned and spent (likely zombie kills and barrel/box loot, spent with the Adventurer).
- World saving: undecided.
- Fishing minigame: not designed yet.
- Guns: only if there is time.
