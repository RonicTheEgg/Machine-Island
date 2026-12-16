# Machine Island todo

Work top to bottom, one item per branch. The same list is on the Miro design board under "Build order".

## Done
- [x] pause menu
- [x] inventory, hotbar, item drop and pickup (singleplayer and multiplayer)
- [x] procedural island terrain, ocean, grass, trees, terrain collision

## Foundations
1. [x] patch: guard `material_override` in the terrain `height` setter
2. [x] patch: clear `removed_level_items` on level change or reload
3. [x] patch: show the room id to the host after hosting, remove the unused duplicate `host_room()` in `NetworkHandler`
4. [x] patch: player model snaps when turning (smooth turning in `camera_component.gd` does not work yet)
5. [x] patch: remove the stale Join `pressed` connection in `main_game.tscn` to `LevelManager._on_join_pressed` (method does not exist, errors when Join is pressed)
6. [x] patch: main menu waits for relay authentication before enabling Host and Join, and handles a failed host or join (Join hides the menu before the room connects)
7. [ ] patch: conventions in `terrain.gd` (no `class_name`, script order) and `level_manager.gd` (untyped `TEST_LEVEL_01`, `transtition_root` typo)
8. [ ] patch: move `move_and_slide()` out of `AnimationComponent._process` into `MovementComponent._physics_process` (movement currently runs per rendered frame, and the animation component does two jobs; its null checks also run after `parent` is used)
9. [ ] patch: add a typed static `find_in(node)` to every existing component (none have one yet)
10. [ ] patch: handle NodeTunnel `forced_disconnect` and dropped connections mid-game (no feedback, the player is left in a dead session)
11. [ ] feature: show the selected hotbar item in the player's hand (sets up tools, weapons, building)
12. [ ] feature: tool functionality (equip)

## Gathering
13. [ ] feature: tree chop logic
14. [ ] feature: all raw resources
15. [ ] feature: stone spawning
16. [ ] feature: stone break logic

## Survival and combat
17. [ ] feature: health component and damage (needed by drowning, zombies, potions and friendly fire)
18. [ ] feature: stamina
19. [ ] feature: swimming and drowning (swimming uses no stamina)
20. [ ] patch: player bounds, stop walking out into the sea (ties into swimming)
21. [ ] feature: death and respawn (items drop with a toggle, respawn at the default spawn)
22. [ ] feature: zombie logic
23. [ ] patch: move inventory authority to the host (before currency, chests and trading)
24. [ ] feature: currency
25. [ ] feature: potions (healing for now)

## Polish
26. [ ] patch: sand color near the shoreline in the terrain shader

## Later (not ordered yet)
- hunger, and cooking at a campfire
- processing stations: construction bench, grinder, anvil
- building system with the hammer, bedroll respawn point, chests
- fishing with a bucket (minigame not designed)
- Adventurer trader
- Cyborg enemy (spawned by the Criminal) and the Criminal boss fight
- lobby flow and the intro cutscene
- level changes in multiplayer: tell clients to load the new level, clear dropped items in `EntityRoot`
- guns (future, not confirmed)

## Open design questions
- Core loop is not finalized.
- Currency: how it is earned and spent (likely zombie kills and barrel/box loot, spent with the Adventurer).
- World saving: undecided.
- Fishing minigame: not designed yet.
- Guns: only if there is time.
- Potion effects beyond healing.
