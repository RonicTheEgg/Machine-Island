# Machine Island todo

Version 0.28.4-dev (versioning rules in `architecture.md`). Each finished patch or feature bumps it.

Work top to bottom, one item per branch.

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
11. [x] patch: replace absolute `get_tree().root.get_node("MainGame/...")` lookups with exported references or Events (`player.gd` finds LevelManager and MultiplayerSpawner, `camera_component.gd` finds PauseMenu); breaks if MainGame is renamed or restructured; also switch path lookups of components to `find_in()` (`player.gd` uses `$Components/InventoryComponent`, `multiplayer_spawner.gd` uses `get_node_or_null("InteractionComponent")`)
12. [x] feature: show the selected hotbar item in the player's hand (sets up tools, weapons, building) (0.11.0)
13. [x] patch: dropped items sometimes disappear, in singleplayer and multiplayer (they tunneled through the terrain collision and rolled far downhill, often into the sea; in multiplayer the relay dropped the client's drop RPC because player sync used up the host's bandwidth; sync now runs at 20 Hz with On Change for resting items and rarely changing properties, and a failed host spawn returns the item to the client) (0.11.1)
14. [x] feature: tool functionality (starter axe, swinging and punching synced in multiplayer, durability data that survives drop and pickup) (0.12.0)

## Multiplayer
15. [x] patch: the host plays too (Play replaces Continue on the host's room screen and spawns the host's own player) (0.13.4)
65. [x] feature: multiplayer peer head follows where the camera is looking (camera pitch is synced; head, neck and upper chest bend towards it, and the body catches up when turning on the spot) (0.14.0)

## Gathering
16. [x] feature: tree chop logic (axe or slow punching, 4 to 7 axe hits by tree size, falling trees with solid stumps, 2 to 4 logs, shake, wood chips, reticle prompts, late joiners see chopped trees) (0.15.0)
17. [x] feature: all raw resources (stone, planks, scrap metal, raw fish, large raw fish and zombie meat as items: hold, drop, stack, pick up; a test stack of each lies near the spawn) (0.17.0)
18. [x] feature: stone spawning (about 250 solid rocks in clusters of 2 to 4: among the trees, on high ground and on slopes too steep for trees) (0.20.0)
19. [x] feature: stone break logic (starter pickaxe, 5 to 8 hits by rock size, 2 to 4 stone, rocks shrink with every hit and burst, other tools do nothing, late joiners don't see mined rocks) (0.20.0)
20. [x] feature: lootable cardboard boxes (modest loot) and barrels (good loot) (40 boxes and 15 barrels in small camps and on the beach, hold interact to open, 1 to 2 or 3 to 5 items pop out, they stay open and empty, late joiners see opened ones) (0.21.0)

## Survival and combat
21. [x] feature: health component and damage (100 health decided by the host, fall damage, friendly fire as a host switch that is off by default, slow healing up to half health, health bar, red flash and hurt sound; at 0 health a simple respawn with all items until 25) (0.22.0)
22. [x] feature: stamina (only sprinting drains it: 10 s from full; refills in 5 s after a 1 s rest; at 0 no sprinting until 20% is back; bar right of the health bar; local to each player, nothing synced) (0.25.0)
23. [x] feature: swimming and drowning (3 m/s, sprinting 5 m/s; full stamina lasts 30 s in deep water, also while floating, and sprinting costs 1.3 times as much; at 0 stamina 5 health per second, and drowning kills without a knock; falling into deep water never hurts; hands can pick up and loot but not swing; knocked players float and can be towed ashore; dropped items float; Mixamo swimming and floating animations) (0.26.0)
24. [x] patch: player bounds (a current pushes swimmers back towards the island, from 200 m out, stronger the further they go) (0.26.0)
25. [x] feature: death and respawn (death animation, a drone shot that circles the body, a menu with a Respawn button, all items scatter around the body, host switch to keep inventories, respawn at the default spawn) (0.23.0)
82. [x] feature: knocked state, multiplayer only (at 0 health a player is knocked: third-person view, crawling at 1 m/s, a bleed bar that drains in 1 minute and takes the hits, hold E 3 s to give up; others revive them by holding E 10 s for 20 health, which pauses the bleeding; others pick them up and put them down with right click and carry them at normal speed with their hands full; the carried player can break free with Space; bleeding out leads to the normal death, see 25; singleplayer skips it; Mixamo animations through an import script) (0.24.0)
91. [x] feature: blocking and parrying (right click: the first 0.4 s parry, holding on blocks, a quick tap only parries; blocking covers the front and takes stamina equal to the damage, bare hands 1.5 times as much and 30% leaks; a parry gives 15 stamina and a 1.5 times stronger next hit within 2 s, a missed tap costs 10; at 0 stamina the guard breaks for 1 s; sprint makes it a fast walk; Mixamo animations on the upper body, both hands in first person) (0.28.0)
100. [ ] patch: right click prompt icon for every right click in the game (the reticle only has `interact_icon` and `attack_icon`, so the carry prompts show the interact icon next to "Right click to carry"; add a right click mouse icon to `Reticle` and use it for: carry a knocked player, put the carried player down (`InteractionController`), block and parry (works without a prompt since 0.28.0), and the right click in the inventory (take half, place one, drop one outside the panels); show the hold or tap difference for block and parry; right click drops one item from the cursor also deserves a hint; the icons follow keyboard and mouse until controllers exist, see 69; the knocked HUD text "Space to break free   Hold E to give up" stays text)
102. [x] patch: server strain (dropping 128 items one by one filled the relay's limit, because every moving item sent its position reliably 10 times a second; the relay then drops the peer with "Session limit reached" and the game froze. Items now send only events, in small batches with a cap (`ItemSync`), every peer simulates the fall itself, 3 or more of the same item merge (`ItemMerger`), lost batches are noticed and resent, and a dead connection ends the session with a message: 16 KiB down to 1.5 KiB in the worst 250 ms) (0.28.4)
101. [ ] feature: day and night cycle (zombies spawn during the night, see 26; the host decides the time and sends it now and then, every peer moves the sun by itself, late joiners ask for the time; the sky is a fixed sunset panorama, so `sky_clouds.gdshader` needs a night look and the sun direction has to follow the light, `use_scene_light`; not designed yet: length of day and night, how dark the night is, light sources, whether sleeping skips the night, whether zombies vanish or burn in the morning)
26. [ ] feature: zombie logic (zombies spawn during the night, see 101; zombies drop zombie meat, and ignore knocked players: `Player.is_knocked`; sounds are ready: `zombie_alert`, `zombie_groan` now and then, `zombie_death`, player footsteps, punch sounds for attacks and hits, the plain impact when hit; their attacks have to go through `BlockComponent.receive_hit()` before `apply_damage()`, and `BlockComponent.attacker_parried` tells them to stagger)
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
49. [ ] patch: sync the cloud time offset so all players see the same clouds (they drift from each peer's own `TIME` now)
50. [ ] patch: level changes in multiplayer: tell clients to load the new level, clear dropped items in `EntityRoot`
51. [ ] patch: remove the leftover `.tscn*.tmp` files in `src/ui` and `src/core/main_game`
52. [x] patch: hold the item in the player's right hand (`HandAnchor`) in first person too, with a proper grip, and a bigger axe (0.12.1)
53. [ ] patch: client drop and pickup requests wait for the host's confirmation and retry if none comes (the relay can drop acknowledged reliable packets when a peer is over its bandwidth cap)
54. [ ] patch: report to NodeTunnel `relay-server` that reliable packets are acknowledged and then dropped under its rate limit
55. [x] patch: `InteractionController._request_pickup_item` should check that the sender owns that player, like the drop RPC does, and that the item is in reach (the host checks the owner, free hands and the distance) (0.28.4)
56. [x] patch: durability bar on inventory slots (done with 16, 0.15.0)
57. [ ] patch: remove the starter axe and starter pickaxe from `starting_items` on the Player's InventoryComponent once the helicopter has starting loot (with 44)
58. [x] feature: first-person camera and held item motion (bob, sway, strafe tilt, landing, sprint, swing kick) and a more natural hand position (0.13.0)
59. [ ] feature: settings menu with a camera motion slider (`ViewMotionComponent.camera_strength`, 0 turns it off; for players who get motion sick; `play_hurt()` should follow it too, and the host should be able to change friendly fire and keep inventory during a game, and singleplayer needs the keep inventory switch too)
60. [x] patch: first-person axe held upright at the right edge with the blade side-on, and a harder side chop (0.13.1)
61. [x] patch: first-person axe blade faces forward, and a smoother forward chop with a softer camera kick (0.13.2)
62. [x] patch: first-person axe leans further left, and the first-person chop follows the hand path of the third-person attack animation (0.13.3)
63. [ ] patch: show the room id in the pause menu while hosting (after Play the host can't see or copy it anymore)
64. [ ] patch: ignore the pause key while the main menu is open (closing the pause menu there captures the mouse)
66. [ ] patch: use `screen_relative` instead of `relative` for mouse look in `camera_component.gd` (`relative` is scaled by the window stretch, so sensitivity changes with the window size)
67. [ ] feature: remaster the UI elements (menus, inventory, hotbar, pause menu) with the Kenney UI pack in `assets/models/ui/general`; build on `src/ui/ui_theme.tres`, which already sets the Kenney font
68. [x] feature: sounds (chopping, punching, falling trees, footsteps, landing, dropped items, pickup, tool break, hotbar, inventory, menus) (0.16.0)
94. [x] feature: new sound effects from `assets/audio/sfx/new_sfx` (trimmed to start on the sound; male and female voices for hurt, death, knocked, revived and out of breath; fall hurt; jump; equip; swings and flesh hits by tool; new tree chop, punch, leaves and fall; item drop; loot pops; respawn; fall wind; low health heartbeat; knocked, revive and carry sounds; water) (0.27.0)
71. [x] feature: dropped stacks show how many items they hold, above the item (0.16.0)
72. [x] patch: swing sound for tools and punches that miss (0.27.0)
73. [ ] patch: test tree chopping, rock mining, opening boxes and barrels, health, stamina, friendly fire, dying and respawning, swimming, drowning and towing, blocking and parrying (is the 0.4 s window fair with relay lag?), the knocked state, reviving, carrying, dropped item sync, sounds and the stack label over the real NodeTunnel relay (so far only tested with direct ENet host and client processes)
74. [ ] patch: tune the `SoundData` volumes by ear in `src/resources/sounds/` (set by measured loudness only; the 0.27.0 sounds too, and `HarvestEffectsComponent.fall_impact_time` on the tree)
95. [ ] patch: pick the voice with the skin (male or female `VoiceData` on `VoiceComponent`, synced; needs the skin choice)
96. [ ] patch: find a use for `cloth_rustle`, `slow_breathing` and `metal_clink`, or delete them
97. [ ] patch: delete `src/resources/sounds/player_hurt.tres`, `tree_cut.tres` and `tree_land.tres` (no longer used), and move `assets/audio/sfx/new_sfx` out of the project or give it a `.gdignore` (the mp3 sources are imported and exported with the game)
98. [ ] patch: a pickaxe or any other wrong tool on a tree plays the punch sound (`tree_punch` is the weak hit sound)
99. [ ] patch: out of breath only plays for the player itself, because stamina isn't synced
75. [ ] patch: remove the `TestResources` node from `map.tscn` once the resources can be gathered (the stone and scrap metal are already gone, zombie meat with 26, fish with 40; planks with 35)
76. [x] patch: items placed in a level stay frozen on the host in multiplayer, so they never fall or roll (the level loads in the main menu, before the host has a peer id, and `InteractionComponent`, `FallRecoveryComponent` and `ImpactSoundComponent` check `is_server()` in `_ready()`); until then place them exactly on the ground (they simulate on every peer like dropped ones) (0.28.4)
77. [x] feature: hovering an item in the open inventory shows its name (0.18.0)
78. [ ] feature: show the item name for controller focus too (`ItemTooltip` is already placed by the slot; needs slot focus, with 69)
79. [x] feature: inventory upgrade (9 hotbar slots with their keys, raised from the screen edge, 27 main slots, larger restyled slots, right click outside drops one item, softer pickup sound, punching with an item uses the bare hand punch) (0.19.0)
107. [ ] feature: inventory improvement (hover an item in the open inventory and press Q to drop one of it; hold Q and after a short wait (a few seconds) it keeps dropping one item at a time, quickly, until released; with a stack on the cursor, holding right click and moving over other slots puts down one item in each slot it passes; needs a drop rate cap and a check of the relay budget, since every drop is an RPC from a client to the host and a spawn event for every peer (`ItemSync`, see 102); the Q hint belongs in the inventory prompts, see 100; the wait and the speed are not decided)
80. [ ] patch: some rocks and trees float above or sink into the ground (about 50 rocks and 65 trees are more than 0.3 m too high, up to 1.3 m): they are placed with `Terrain.get_height()`, but the mesh is coarser. Use `get_surface_height()`, like the boxes and barrels do
83. [x] patch: softer hurt sound, and passive healing slowed from 2 health per second to 1 per 3 seconds (0.22.1)
84. [x] patch: items in a pile never came to rest and were synced forever, about 15 KiB/s for a full inventory (they now freeze once settled, `SettleComponent`) (0.23.0)
85. [ ] patch: items lying on a rock or tree that gets harvested may hang in the air (only a removed item wakes the items around it, `SettleComponent.wake()`)
86. [ ] patch: late joiners don't see a revive that is already running (the reviver stands until the revive ends); `ReviveComponent` has no `request_state()` yet
87. [x] patch: sounds for the knocked state (falling, groan, crawling steps, heartbeat, kneeling, gasp when revived, picking up, putting down, breaking free) (0.27.0)
88. [ ] patch: a carried player has no collision, so it passes through trees and walls in its carrier's arms (it is put down in front of the carrier, never inside a wall)
89. [x] patch: knocked players get a big hitbox along the body, so the revive and carry prompt shows up easily and stays on the target while kneeling (0.24.1)
90. [x] patch: `tools/` folder with the headless test runner, the knock and death suites, screenshots and an animation preview (0.24.2)
92. [x] patch: sounds for the water (splashes for players and items, swimming strokes, treading water, underwater ambience; drowning stays silent) (0.27.0)
93. [ ] patch: underwater look while the camera is below the surface (after a high fall into the sea; now you see through the water)
105. [x] patch: downed players roll over and go limp when they die, instead of freezing in their pose (0.28.0)
106. [ ] patch: test dropping, merging and joining late over the real relay (so far only against a simulation of its limits), and what happens when the host itself gets dropped by the relay
103. [ ] patch: nothing on screen shows that the stronger hit after a parry is ready, or how long it lasts
104. [ ] patch: give metal tools and weapons `block_hit_metal` as their `ToolData.block_sound` (with 36; the starter tools use the wood sound)
81. [ ] patch: add potions and currency to the box and barrel loot tables in `src/resources/loot_definitions/` (with 29 and 30)

## Platforms and local play
69. [ ] feature: controller and console support (gamepad input map, menus without a mouse, prompt icons and hotbar key numbers that follow the device using the Xbox, PlayStation and generic icons in `assets/models/ui/icons`; console builds also need a developer account and a Godot console port)
70. [ ] feature: local co-op (split screen; needs 69. `Player.is_local`, the HUD, the mouse and tree streaming all assume one local player and one camera per peer)

## Later (not confirmed)
- guns (only if there is time)

## Open design questions
- Day and night: length of each, how dark the night is, light sources, whether sleeping skips the night, what happens to zombies in the morning.
- Core loop is not finalized.
- Story: is the helicopter tour idea final?
- Currency: name and look, earn rates and prices, what the Adventurer sells (likely earned from zombie kills and barrel/box loot).
- World saving: undecided.
- Fishing minigame: not designed yet.
- Potion effects beyond healing.
