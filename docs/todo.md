# Machine Island todo

Version 0.34.0-dev (versioning rules in `architecture.md`). Each finished patch or feature bumps it.

Work top to bottom, one item per branch. Finished items are deleted (how they work is in `architecture.md`, what was decided in `design.md`). Numbers are never reused; the next free one is 135.

## Survival and combat
28. [ ] patch: move inventory authority to the host (before currency, chests and trading; eating and building already trust the client to have paid)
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
37. [ ] feature: building system with the hammer (fence perimeter, wood frames, plank walls, walls, beds, tents, chests, canvas roof (`structure-canvas`); grow it out of `BuildComponent`, which places the campfire with B now, and tell players about the key)
38. [ ] feature: bedroll respawn point (sleeping sets the spawn point; respawn at the default spawn if the bedroll breaks)
39. [ ] feature: metal tier and fortifying (metal frames, metal panels over planks, metal doorway, roof and wall)
40. [ ] feature: fishing with a bucket (minigame not designed)
127. [ ] feature: fish stand for the campfire (`campfire-fishing-stand`, with 37 or 40; needs cooked fish items, and there is no cooked fish model or icon yet)
113. [ ] feature: gun blueprints (each weapon has its own, all rare; super rare in barrels, a bit more common in the rare chests of 112)
114. [ ] feature: guns (fabricated at the anvil from their blueprint, never found as loot; details when it is their turn; needs 35 and 113; zombies must not pick guns up: `WeaponHolderComponent.can_hold()` takes every item with `ToolData` except bare hands, so give guns none or exclude them there)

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
50. [ ] patch: level changes in multiplayer: tell clients to load the new level, clear dropped items and structures in `EntityRoot`, start the new level's clock (`DayNightComponent` waits for `host_play_requested`)
51. [ ] patch: remove the leftover `.tscn*.tmp` files in `src/ui` and `src/core/main_game`
53. [ ] patch: client drop and pickup requests wait for the host's confirmation and retry if none comes (the relay can drop acknowledged reliable packets when a peer is over its bandwidth cap)
54. [ ] patch: report to NodeTunnel `relay-server` that reliable packets are acknowledged and then dropped under its rate limit
57. [ ] patch: remove the starter axe and starter pickaxe from `starting_items` on the Player's InventoryComponent once the helicopter has starting loot (with 44)
59. [ ] feature: settings menu: the graphics options and presets exist (`GraphicsSettings`, applied by the `Settings` autoload, see architecture.md, Graphics settings), plus a camera motion slider (`ViewMotionComponent.camera_strength`, 0 turns it off; for players who get motion sick; `play_hurt()` should follow it too, and the host should be able to change friendly fire and keep inventory during a game, and singleplayer needs the keep inventory switch too)
63. [ ] patch: show the room id in the pause menu while hosting (after Play the host can't see or copy it anymore)
64. [ ] patch: ignore the pause key while the main menu is open (closing the pause menu there captures the mouse)
66. [ ] patch: use `screen_relative` instead of `relative` for mouse look in `camera_component.gd` (`relative` is scaled by the window stretch, so sensitivity changes with the window size)
67. [ ] feature: remaster the UI elements (menus, inventory, hotbar, pause menu) with the Kenney UI pack in `assets/models/ui/general`; build on `src/ui/ui_theme.tres`, which already sets the Kenney font
73. [ ] patch: test tree chopping, rock mining, opening boxes and barrels, health, stamina, friendly fire, dying and respawning, swimming, drowning and towing, blocking and parrying (is the 0.4 s window fair with relay lag?), zombies (10 Hz sync for up to 40, attacks and parries with lag), the time of day for clients and late joiners, the knocked state, reviving, carrying, dropped item sync, sounds, the stack label, eating and campfires (placing, stand, fuel, cooking, late joiners) over the real NodeTunnel relay (so far only tested with direct ENet host and client processes)
74. [ ] patch: tune the `SoundData` volumes by ear in `src/resources/sounds/` (set by measured loudness only; the 0.27.0 sounds too, and `HarvestEffectsComponent.fall_impact_time` on the tree)
95. [ ] patch: pick the voice with the skin (male or female `VoiceData` on `VoiceComponent`, synced; needs the skin choice)
96. [ ] patch: find a use for `cloth_rustle`, `slow_breathing` and `metal_clink`, or delete them
97. [ ] patch: delete `src/resources/sounds/player_hurt.tres`, `tree_cut.tres` and `tree_land.tres` (no longer used)
98. [ ] patch: a pickaxe or any other wrong tool on a tree plays the punch sound (`tree_punch` is the weak hit sound)
99. [ ] patch: out of breath only plays for the player itself, because stamina isn't synced
133. [ ] patch: sounds for hanging food on the stand and adding a log to a fire, if wanted (needs the files)
129. [ ] patch: other players don't see someone eat (no clip for it)
130. [ ] patch: grass grows through campfires and later buildings (leave it out around structures in `Terrain.build_grass_chunk()`)
131. [ ] patch: update the `zombies` test suite to the tuned zombies: it expects 10 to 15 damage and a player 14 m behind not being noticed, the water attack check fails now and then, and the host script uses a freed zombie; "drops 1 meat" fails now and then too
134. [ ] patch: check the sound levels of `bite`, `campfire_start`, `fire_crackle` and `meat_cooked` in game (`volume_db` in their `SoundData`)
132. [ ] patch: tune hunger, the food values, the eating pose (`_MOUTH_OFFSET` in `HeldItemComponent`) and the fire's light and flames by playing
75. [ ] patch: remove the `TestResources` node from `map.tscn` once the resources can be gathered (the stone and scrap metal are already gone, zombie meat now drops from zombies, fish with 40; planks with 35)
78. [ ] feature: show the item name for controller focus too (`ItemTooltip` is already placed by the slot; needs slot focus, with 69)
107. [ ] feature: inventory improvement (hover an item in the open inventory and press Q to drop one of it; hold Q and after a short wait (a few seconds) it keeps dropping one item at a time, quickly, until released; with a stack on the cursor, holding right click and moving over other slots puts down one item in each slot it passes, for as long as it is held; double left click on an item takes every item of that kind in the whole inventory, hotbar included, into the held stack, up to the stack size; needs a drop rate cap and a check of the relay budget, since every drop is an RPC from a client to the host and a spawn event for every peer (`ItemSync`, see World item sync in `architecture.md`); the Q hint belongs in `InventoryHint`; the wait and the speed are not decided)
80. [ ] patch: some rocks and trees float above or sink into the ground (about 50 rocks and 65 trees are more than 0.3 m too high, up to 1.3 m): they are placed with `Terrain.get_height()`, but the mesh is coarser. Use `get_surface_height()`, like the boxes and barrels do
85. [ ] patch: items lying on a rock or tree that gets harvested may hang in the air (only a removed item wakes the items around it, `SettleComponent.wake()`)
86. [ ] patch: late joiners don't see a revive that is already running (the reviver stands until the revive ends); `ReviveComponent` has no `request_state()` yet
88. [ ] patch: a carried player has no collision, so it passes through trees and walls in its carrier's arms (it is put down in front of the carrier, never inside a wall)
106. [ ] patch: test dropping, merging and joining late over the real relay (so far only against a simulation of its limits), and what happens when the host itself gets dropped by the relay
115. [ ] patch: the block prompt also shows on teammates while friendly fire is off, because only the host knows the rule; sync `friendly_fire` to clients and hide it then (with 59)
116. [ ] patch: the knocked HUD and the hotbar write their keys as text (Space, Hold E); use input icons there too (with 69)
103. [ ] patch: nothing on screen shows that the stronger hit after a parry is ready, or how long it lasts
104. [ ] patch: give metal tools and weapons `block_hit_metal` as their `ToolData.block_sound` (with 36; the starter tools use the wood sound)
81. [ ] patch: add potions and currency to the box and barrel loot tables in `src/resources/loot_definitions/` (with 29 and 30)
117. [ ] patch: tune zombies in the editor: the hit times, damage factors and speeds of the moves in `zombie.tres` (found from the arm swings in the clips, not seen), `emerge_speed`, `alert_speed` and the walk and run clip speeds on `ZombieAnimationComponent`, the glow, and whether `burrow_up` looks like coming out of the ground (it starts lying flat 1.2 m ahead; a sink into the ground may be needed)
118. [ ] patch: zombies have no pathfinding: they walk straight at their goal and step aside when stuck, so rocks, steep slopes and later buildings can hold them (a navigation mesh of the island)
119. [ ] patch: only sync zombies near each player (`MultiplayerSynchronizer` visibility filters), and measure the zombie traffic over the real relay
126. [ ] patch: zombies make no sound or effect when they enter or leave the water (a splash like the player's, `SwimSoundComponent`), and they don't hear a swimming player any differently; tune `swim_speed`, `drown_time`, `swim_damage_factor` and `swim_attack_speed` in `zombie.tres` by playing a chase through the water
124. [ ] patch: the zombie flinch is a full-body clip on the AnimationPlayer, so a running zombie's feet slide for `hit_time` (0.6 s) and it doesn't flinch during an attack or the scream; an AnimationTree with an upper-body one-shot (like the player's) would fix both
125. [ ] asset: rename the player hit clips to snake_case like the others (`Big Hit To Head.fbx` and so on) in the FileSystem dock, and update `source_file` in `player_retarget.tres` to match
121. [ ] patch: `zombie.tscn` carries its own copy of the player's model and skeleton (147 KB); move the model into one scene both use
122. [ ] patch: delete `assets/models/characters/characterMedium.fbx` if nothing else will use it (zombies use the player's model)
123. [ ] patch: the project instructions call layer 2 "Player", but players are on layer 1 with the world; only the knocked hitbox is on 2 (zombies are on 3)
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
