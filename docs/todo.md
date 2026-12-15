# Machine Island todo

Work top to bottom, one item per branch. The same list is on the Miro design board under "Build order".

## Done
- [x] pause menu
- [x] inventory, hotbar, item drop and pickup (singleplayer and multiplayer)
- [x] procedural island terrain, ocean, grass, trees, terrain collision

## Foundations
1. [ ] patch: guard `material_override` in the terrain `height` setter
2. [ ] patch: clear `removed_level_items` on level change or reload
3. [ ] patch: show the room id to the host after hosting, remove the unused duplicate `host_room()` in `NetworkHandler`
4. [ ] patch: player model snaps when turning (smooth turning in `camera_component.gd` does not work yet)
5. [ ] feature: show the selected hotbar item in the player's hand (sets up tools, weapons, building)
6. [ ] feature: tool functionality (equip)

## Gathering
7. [ ] feature: tree chop logic
8. [ ] feature: all raw resources
9. [ ] feature: stone spawning
10. [ ] feature: stone break logic

## Survival and combat
11. [ ] feature: health component and damage (needed by drowning, zombies, potions and friendly fire)
12. [ ] feature: stamina
13. [ ] feature: swimming and drowning (swimming uses no stamina)
14. [ ] patch: player bounds, stop walking out into the sea (ties into swimming)
15. [ ] feature: death and respawn (items drop with a toggle, respawn at the default spawn)
16. [ ] feature: zombie logic
17. [ ] patch: move inventory authority to the host (before currency, chests and trading)
18. [ ] feature: currency
19. [ ] feature: potions (healing for now)

## Polish
20. [ ] patch: sand color near the shoreline in the terrain shader

## Later (not ordered yet)
- hunger, and cooking at a campfire
- processing stations: construction bench, grinder, anvil
- building system with the hammer, bedroll respawn point, chests
- fishing with a bucket (minigame not designed)
- Adventurer trader
- Cyborg enemy (spawned by the Criminal) and the Criminal boss fight
- lobby flow and the intro cutscene
- guns (future, not confirmed)

## Open design questions
- Core loop is not finalized.
- Currency: how it is earned and spent (likely zombie kills and barrel/box loot, spent with the Adventurer).
- World saving: undecided.
- Fishing minigame: not designed yet.
- Guns: only if there is time.
- Potion effects beyond healing.
