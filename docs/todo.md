# Machine Island todo

Version 0.9.1-dev (versioning rules in `architecture.md`). Each finished patch or feature bumps it.

Work top to bottom, one item per branch. The same list is on the Miro design board under "Build order".

## Done
- [x] pause menu
- [x] inventory, hotbar, item drop and pickup (singleplayer and multiplayer)
- [x] procedural island terrain, ocean, grass, trees, terrain collision
- [x] feature: volumetric clouds with parallax over a cloudless skybox (0.9.0)

## Foundations
1. [x] patch: guard `material_override` in the terrain `height` setter
2. [x] patch: clear `removed_level_items` on level change or reload
3. [x] patch: show the room id to the host after hosting, remove the unused duplicate `host_room()` in `NetworkHandler`
4. [x] patch: player model snaps when turning (smooth turning in `camera_component.gd` does not work yet)
5. [x] patch: remove the stale Join `pressed` connection in `main_game.tscn` to `LevelManager._on_join_pressed` (method does not exist, errors when Join is pressed)
6. [x] patch: main menu waits for relay authentication before enabling Host and Join, and handles a failed host or join (Join hides the menu before the room connects)
7. [x] patch: conventions in `terrain.gd` (no `class_name`, script order) and `level_manager.gd` (untyped `TEST_LEVEL_01`, `transtition_root` typo)
8. [x] patch: move `move_and_slide()` out of `AnimationComponent._process` into `MovementComponent._physics_process` (movement currently runs per rendered frame, and the animation component does two jobs; its null checks also run after `parent` is used)
9. [x] patch: add a typed static `find_in(node)` to every existing component (none have one yet)
10. [x] patch: handle NodeTunnel `forced_disconnect` and dropped connections mid-game (no feedback, the player is left in a dead session)
11. [ ] patch: replace absolute `get_tree().root.get_node("MainGame/...")` lookups with exported references or Events (`player.gd` finds LevelManager and MultiplayerSpawner, `camera_component.gd` finds PauseMenu); breaks if MainGame is renamed or restructured; also switch path lookups of components to `find_in()` (`player.gd` uses `$Components/InventoryComponent`, `multiplayer_spawner.gd` uses `get_node_or_null("InteractionComponent")`)
12. [ ] feature: show the selected hotbar item in the player's hand (sets up tools, weapons, building)
13. [ ] feature: tool functionality (equip)

## Gathering
14. [ ] feature: tree chop logic
15. [ ] feature: all raw resources
16. [ ] feature: stone spawning
17. [ ] feature: stone break logic

## Survival and combat
18. [ ] feature: health component and damage (needed by drowning, zombies, potions and friendly fire)
19. [ ] feature: stamina
20. [ ] feature: swimming and drowning (swimming uses no stamina)
21. [ ] patch: player bounds, stop walking out into the sea (ties into swimming)
22. [ ] feature: death and respawn (items drop with a toggle, respawn at the default spawn)
23. [ ] feature: zombie logic
24. [ ] patch: move inventory authority to the host (before currency, chests and trading)
25. [ ] feature: currency
26. [ ] feature: potions (healing for now)

## Polish
27. [ ] patch: sand color near the shoreline in the terrain shader
28. [ ] patch: pause menu "Leave game" button that calls `MainGame.return_to_menu()` and closes the room (Quit closes the whole game; the host leaving should also be handled cleanly for clients)

## Later (not ordered yet)
- hunger, and cooking at a campfire
- processing stations: construction bench, grinder, anvil
- building system with the hammer, bedroll respawn point, chests
- fishing with a bucket (minigame not designed)
- Adventurer trader
- Cyborg enemy (spawned by the Criminal) and the Criminal boss fight
- lobby flow and the intro cutscene
- sync the cloud time offset so all players see the same clouds (they drift from each peer's own `TIME` now)
- level changes in multiplayer: tell clients to load the new level, clear dropped items in `EntityRoot`
- guns (future, not confirmed)

## Open design questions
- Core loop is not finalized.
- Currency: how it is earned and spent (likely zombie kills and barrel/box loot, spent with the Adventurer).
- World saving: undecided.
- Fishing minigame: not designed yet.
- Guns: only if there is time.
- Potion effects beyond healing.
