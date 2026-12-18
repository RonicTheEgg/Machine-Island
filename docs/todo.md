# Machine Island todo

Version 0.29.1-dev (versioning rules in `architecture.md`). Each finished patch or feature bumps it.

Work top to bottom, one item per branch. Finished items are deleted (how they work is in `architecture.md`, what was decided in `design.md`). Numbers are never reused; the next free one is 115.

## Survival and combat
100. [ ] patch: right click prompt icon for every right click in the game (the reticle only has `interact_icon` and `attack_icon`, so the carry prompts show the interact icon next to "Right click to carry"; add a right click mouse icon to `Reticle` and use it for: carry a knocked player, put the carried player down (`InteractionController`), block and parry (works without a prompt since 0.28.0), and the right click in the inventory (take half, place one, drop one outside the panels); show the hold or tap difference for block and parry; right click drops one item from the cursor also deserves a hint; the icons follow keyboard and mouse until controllers exist, see 69; the knocked HUD text "Space to break free   Hold E to give up" stays text)
26. [ ] feature: zombie logic (spawning and burrowing are 110; give them a `NightGlowComponent`, players have one; zombies drop zombie meat, and ignore knocked players: `Player.is_knocked`; sounds are ready: `zombie_alert`, `zombie_groan` now and then, `zombie_death`, player footsteps, punch sounds for attacks and hits, the plain impact when hit; their attacks have to go through `BlockComponent.receive_hit()` before `apply_damage()`, and `BlockComponent.attacker_parried` tells them to stagger)
110. [ ] feature: zombies come out of the ground at night and burrow back into it by day (not all at once: dynamic spawning through the night; the server listens to `DayNightComponent.phase_changed`; with 26)
27. [ ] feature: hunger, and cooking meat and fish at a campfire (raw food gives less hunger and deals a little damage)
28. [ ] patch: move inventory authority to the host (before currency, chests and trading)
29. [ ] feature: currency (earned from zombie kills and box/barrel loot; details undecided)
30. [ ] feature: potions (healing for now)

## Multiplayer social
31. [ ] feature: player names (typed in the main menu, sent to the host and synced to everyone)
32. [ ] feature: player name tags above the player model in multiplayer (not shown on your own player; needs player names)
33. [ ] feature: chatbox (open with a key, messages go through the host to all players, shows names)
34. [ ] feature: runnable commands in the chatbox (`/` prefix, host decides what is allowed; command list not designed yet)

## Crafting and building
35. [ ] feature: processing stations: construction bench (general crafting and buildings), grinder (refining), anvil (make tools)
36. [ ] feature: upgrade tools at the anvil
37. [ ] feature: building system with the hammer (fence perimeter, wood frames, plank walls, walls, beds, tents, chests, canvas roof (`structure-canvas`))
38. [ ] feature: bedroll respawn point (sleeping sets the spawn point; respawn at the default spawn if the bedroll breaks)
39. [ ] feature: metal tier and fortifying (metal frames, metal panels over planks, metal doorway, roof and wall)
40. [ ] feature: fishing with a bucket (minigame not designed)
113. [ ] feature: gun blueprints (each weapon has its own, all rare; super rare in barrels, a bit more common in the rare chests of 112)
114. [ ] feature: guns (fabricated at the anvil from their blueprint, never found as loot; details when it is their turn; needs 35 and 113)

## World
111. [ ] feature: beaches (with 45)
112. [ ] feature: isolated islands with chests that hold rare loot (how players get there is open, see the questions below; `chest_open` and `chest_close` sounds are ready)

## Story and enemies
41. [ ] feature: Adventurer trader (spends currency)
42. [ ] feature: Cyborg enemy (spawned by the Criminal, tougher than zombies)
43. [ ] feature: the Criminal boss fight and the ending
44. [ ] feature: lobby flow and the intro cutscene (helicopter tour shot down by the Criminal, starting loot in the helicopter; can mask loading)

## Polish
45. [ ] patch: sand color near the shoreline in the terrain shader (then also use different footsteps on sand, see `FootstepComponent`)
46. [ ] patch: pause menu "Leave game" button that calls `MainGame.return_to_menu()` and closes the room (Quit closes the whole game; the host leaving should also be handled cleanly for clients)
47. [ ] patch: raise the arm while holding an item, as other players see it (the grip is right since 0.12.1, but the arm hangs down in idle; the local arm is already raised into view)
48. [ ] patch: stop the first-person held item clipping into walls
49. [ ] patch: sync the cloud time offset so all players see the same clouds (they drift from each peer's own `TIME` now; `DayNightComponent.get_time()` is the same on every peer and could replace it)
50. [ ] patch: level changes in multiplayer: tell clients to load the new level, clear dropped items in `EntityRoot`, start the new level's clock (`DayNightComponent` waits for `host_play_requested`)
51. [ ] patch: remove the leftover `.tscn*.tmp` files in `src/ui` and `src/core/main_game`
53. [ ] patch: client drop and pickup requests wait for the host's confirmation and retry if none comes (the relay can drop acknowledged reliable packets when a peer is over its bandwidth cap)
54. [ ] patch: report to NodeTunnel `relay-server` that reliable packets are acknowledged and then dropped under its rate limit
57. [ ] patch: remove the starter axe and starter pickaxe from `starting_items` on the Player's InventoryComponent once the helicopter has starting loot (with 44)
59. [ ] feature: settings menu with a camera motion slider (`ViewMotionComponent.camera_strength`, 0 turns it off; for players who get motion sick; `play_hurt()` should follow it too, and the host should be able to change friendly fire and keep inventory during a game, and singleplayer needs the keep inventory switch too)
63. [ ] patch: show the room id in the pause menu while hosting (after Play the host can't see or copy it anymore)
64. [ ] patch: ignore the pause key while the main menu is open (closing the pause menu there captures the mouse)
66. [ ] patch: use `screen_relative` instead of `relative` for mouse look in `camera_component.gd` (`relative` is scaled by the window stretch, so sensitivity changes with the window size)
67. [ ] feature: remaster the UI elements (menus, inventory, hotbar, pause menu) with the Kenney UI pack in `assets/models/ui/general`; build on `src/ui/ui_theme.tres`, which already sets the Kenney font
73. [ ] patch: test tree chopping, rock mining, opening boxes and barrels, health, stamina, friendly fire, dying and respawning, swimming, drowning and towing, blocking and parrying (is the 0.4 s window fair with relay lag?), the time of day for clients and late joiners, the knocked state, reviving, carrying, dropped item sync, sounds and the stack label over the real NodeTunnel relay (so far only tested with direct ENet host and client processes)
74. [ ] patch: tune the `SoundData` volumes by ear in `src/resources/sounds/` (set by measured loudness only; the 0.27.0 sounds too, and `HarvestEffectsComponent.fall_impact_time` on the tree)
95. [ ] patch: pick the voice with the skin (male or female `VoiceData` on `VoiceComponent`, synced; needs the skin choice)
96. [ ] patch: find a use for `cloth_rustle`, `slow_breathing` and `metal_clink`, or delete them
97. [ ] patch: delete `src/resources/sounds/player_hurt.tres`, `tree_cut.tres` and `tree_land.tres` (no longer used), and move `assets/audio/sfx/new_sfx` out of the project or give it a `.gdignore` (the mp3 sources are imported and exported with the game)
98. [ ] patch: a pickaxe or any other wrong tool on a tree plays the punch sound (`tree_punch` is the weak hit sound)
99. [ ] patch: out of breath only plays for the player itself, because stamina isn't synced
75. [ ] patch: remove the `TestResources` node from `map.tscn` once the resources can be gathered (the stone and scrap metal are already gone, zombie meat with 26, fish with 40; planks with 35)
78. [ ] feature: show the item name for controller focus too (`ItemTooltip` is already placed by the slot; needs slot focus, with 69)
107. [ ] feature: inventory improvement (hover an item in the open inventory and press Q to drop one of it; hold Q and after a short wait (a few seconds) it keeps dropping one item at a time, quickly, until released; with a stack on the cursor, holding right click and moving over other slots puts down one item in each slot it passes; needs a drop rate cap and a check of the relay budget, since every drop is an RPC from a client to the host and a spawn event for every peer (`ItemSync`, see World item sync in `architecture.md`); the Q hint belongs in the inventory prompts, see 100; the wait and the speed are not decided)
80. [ ] patch: some rocks and trees float above or sink into the ground (about 50 rocks and 65 trees are more than 0.3 m too high, up to 1.3 m): they are placed with `Terrain.get_height()`, but the mesh is coarser. Use `get_surface_height()`, like the boxes and barrels do
85. [ ] patch: items lying on a rock or tree that gets harvested may hang in the air (only a removed item wakes the items around it, `SettleComponent.wake()`)
86. [ ] patch: late joiners don't see a revive that is already running (the reviver stands until the revive ends); `ReviveComponent` has no `request_state()` yet
88. [ ] patch: a carried player has no collision, so it passes through trees and walls in its carrier's arms (it is put down in front of the carrier, never inside a wall)
106. [ ] patch: test dropping, merging and joining late over the real relay (so far only against a simulation of its limits), and what happens when the host itself gets dropped by the relay
103. [ ] patch: nothing on screen shows that the stronger hit after a parry is ready, or how long it lasts
104. [ ] patch: give metal tools and weapons `block_hit_metal` as their `ToolData.block_sound` (with 36; the starter tools use the wood sound)
81. [ ] patch: add potions and currency to the box and barrel loot tables in `src/resources/loot_definitions/` (with 29 and 30)
108. [ ] patch: tune day and night by eye (colours and energies on `SkyLightComponent` in `map.tscn`, the glow on `night_glow_component.tscn`; built without seeing it in the engine), and check how the moving sun's shadows look
109. [ ] patch: delete or shrink the source of `night_sky.png` if the repo gets heavy (43 MB, 16384 x 8192; the game imports it at 8192 x 4096)

## Platforms and local play
69. [ ] feature: controller and console support (gamepad input map, menus without a mouse, prompt icons and hotbar key numbers that follow the device using the Xbox, PlayStation and generic icons in `assets/models/ui/icons`; console builds also need a developer account and a Godot console port)
70. [ ] feature: local co-op (split screen; needs 69. `Player.is_local`, the HUD, the mouse and tree streaming all assume one local player and one camera per peer)

## Open design questions
- Does sleeping in a bedroll skip the night (decide with 38)?
- Core loop is not finalized.
- Isolated islands: how do players get there? The current pushes swimmers back from 200 m out, and the map ends at 256 m.
- Story: is the helicopter tour idea final?
- Currency: name and look, earn rates and prices, what the Adventurer sells (likely earned from zombie kills and barrel/box loot).
- World saving: undecided.
- Fishing minigame: not designed yet.
- Potion effects beyond healing.
