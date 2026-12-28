# Machine Island todo

Version 0.44.1-dev (versioning rules in `architecture.md`). Each finished patch or feature bumps it.

Work top to bottom, one item per branch. Finished items are deleted (how they work is in `architecture.md`, what was decided in `design.md`). Numbers are never reused; the next free one is 190.

## 1. World foundation
67. [ ] feature: rework the UI with the new pack in `assets/models/ui/interface` (menus, inventory, hotbar, pause menu; build on `src/ui/ui_theme.tres`; before any new screen)
69. [ ] feature: controller and console support (gamepad input map, menus without a mouse, prompt icons and hotbar key numbers that follow the device using the Xbox, PlayStation and generic icons in `assets/models/ui/icons`; console builds also need a developer account and a Godot console port)
70. [ ] feature: local couch co-op (split screen, up to 4, offline only, keyboard plus controllers; needs 69. `Player.is_local`, the HUD, the mouse and tree streaming all assume one local player and one camera per peer)
78. [ ] feature: show the item name for controller focus too (`ItemTooltip` is already placed by the slot; needs slot focus, with 69)
116. [ ] patch: the knocked HUD and the hotbar write their keys as text (Space, Hold E); use input icons there too (with 69)

## 2. Food and animals
119. [ ] patch: only sync zombies near each player (`MultiplayerSynchronizer` visibility filters), and measure the zombie traffic over the real relay; matters more on the big island, where players are often far apart
157. [ ] feature: animals and hunting (bull, cow, deer, stag, fox, wolf, donkey, horse, white horse, husky from the user's pack; some fight back; horses eat apples and wheat, donkeys wheat, huskies meat and now and then other animals; slow respawn; all drop raw meat; check the relay budget before syncing them)
172. [ ] feature: farming (till soil, plant seeds, water crops, rain waters them; the seed items and the crop models in `assets/models/world/foliage` are ready; synced and saved)
161. [ ] patch: zombies drop nothing (remove the meat and crystal drops from `zombie.tres`, rename zombie meat to raw meat, update the `zombies` and `food` tests; with 157, or meat has no source until then)
40. [ ] feature: fishing with a bucket (minigame not designed)

## 3. Crafting and base
35. [ ] feature: processing stations: construction bench (general crafting and buildings), grinder (refining), anvil (make tools); basic recipes known from the start, the rest need blueprints; the bench also makes the paddle (`paddle.tres`), which only `/give` can make now
173. [ ] feature: brewing with mushrooms (healing potions, buff potions, poisons or throwables; stronger `StatusEffectData` than the raw `mushroom_*.tres`, the type is rolled when brewed; needs 35)
165. [ ] feature: knife (`Knife.fbx`; a weapon before guns, made at a station)
166. [ ] feature: wooden torch and flashlight (torch lit at a campfire and runs out; `Flashlight.fbx` with batteries from loot, the Adventurer and crafting; needed for the bunker)
37. [ ] feature: building system with the hammer (fence perimeter, wood frames, plank walls, walls, beds, tents, chests, canvas roof (`structure-canvas`); grow it out of `BuildComponent`, which places the campfire and the raft with B now, move both into it, and tell players about the key; pieces snap to a grid and zombies can damage them at night)
118. [ ] patch: zombies have no pathfinding: they walk straight at their goal and step aside when stuck, so rocks, steep slopes and later buildings can hold them (a navigation mesh of the island)
38. [ ] feature: bedroll respawn point (sleeping sets the spawn point and skips the night when most players sleep; respawn at the default spawn if the bedroll breaks)
36. [ ] feature: upgrade and repair tools and weapons at the anvil
104. [ ] patch: give metal tools and weapons `block_hit_metal` as their `ToolData.block_sound` (with 36; the starter tools use the wood sound)
39. [ ] feature: metal tier and fortifying (metal frames, metal panels over planks, metal doorway, roof and wall)
127. [ ] feature: fish stand for the campfire (`campfire-fishing-stand`, with 37 or 40; needs cooked fish items, and there is no cooked fish model or icon yet)

## 4. Story and progression
41. [ ] feature: Adventurer trader (takes crystals (`crystal.tres`) through an action registered with `InventorySyncComponent`; sells the 4 map pieces and gives hints; has lost his memory and hints that he knows he is an NPC)
168. [ ] feature: journal screen and HUD tracker for map pieces, key parts and the next goal (with 138)
178. [ ] feature: item that identifies mushrooms, traded by the Adventurer (turns a ??? Mushroom into one of a known type, one item per effect; with 41 or 173)
42. [ ] feature: Cyborg enemy (the Criminal's machine, tougher than zombies, comes in swarms at the statues)
138. [ ] feature: statues and key parts (4 map pieces lead to 4 statues on the main and isolated islands; a prompt starts a Cyborg swarm, killed ones stay dead after a loss; the 4 key parts open the bunker; the statues are placed, `StatueFieldComponent`; needs 41 and 42)
113. [ ] feature: gun blueprints (each weapon has its own, all rare; super rare in barrels, a bit more common in the rare chests, `bonus_drops` in `rare_chest.tres`)
114. [ ] feature: guns (pistol, revolver, shotgun and flare gun from `assets/models/world/props`, model variants are tiers; the flare gun signals friends, lights an area, scares or burns zombies and is used in the rescue ending; ammo crafted and looted; fabricated at the anvil from their blueprint, never found as loot; needs 35 and 113; zombies must not pick guns up: `WeaponHolderComponent.can_hold()` takes every item with `ToolData` except bare hands, so give guns none or exclude them there)
140. [ ] feature: the Criminal's sealed underground bunker, opened with the key (before 43)
43. [ ] feature: the Criminal boss fight in his underground bunker (Cyborg waves, then him) and the ending (artifact, radio call with `Radio.fbx`, flare, vote to stay or go home)

## 5. Saving, menus and game start
135. [ ] feature: multiplayer world persistence: save and load the world (several named worlds; saves at sunrise, on a timer, on quit and by button; clients get a copy when they leave and can host it; the game has an ending, but a playthrough takes long), and a rejoin system that recognizes players (`Settings.player.install_id` survives a restart, and `PlayerRoster` already sends it to the host) and gives back their items, position, health, hunger, and the knocked or dead state. Whoever leaves while knocked or dying keeps the items. `InventoryComponent.get_stacks()` and `set_stacks()` read and write an inventory; it is lost when the player leaves now
141. [ ] feature: main menu (Play, Settings, Credits, Quit, over a live island flyover; world list with Create New World, join by room code and a public server list; needs 135; check NodeTunnel can list public rooms)
143. [ ] feature: campfire lobby (night scene, players left, buttons right, skin picker; host sets seed (the field is in the main menu now), max players up to 16, difficulty, friendly fire and keep inventory; with 95)
95. [ ] patch: pick the voice with the skin (male or female `VoiceData` on `VoiceComponent`, synced; needs the skin choice)
145. [ ] feature: toggle a world between solo and multiplayer (other players' characters are kept; with 135)
144. [ ] feature: loading screen (progress bar, gameplay tips, helicopter animation; waits for all players)
44. [ ] feature: intro cutscene (adult friends fly a borrowed helicopter to the island, the host pilots, the Criminal shoots it down; starting loot in the helicopter; plays once everyone has loaded; players can vote to skip)
57. [ ] patch: remove the starter axe and starter pickaxe from `starting_items` on the Player's InventoryComponent once the helicopter has starting loot (with 44)
154. [ ] feature: ending screens: rescue cutscene, run stats (days, kills, deaths), credits (with 43)
151. [ ] feature: difficulty Easy, Normal and Hard
59. [ ] feature: settings menu: the graphics options and presets exist (`GraphicsSettings`, applied by the `Settings` autoload, see architecture.md, Graphics settings), plus a camera motion slider (`ViewMotionComponent.camera_strength`, 0 turns it off; for players who get motion sick; `play_hurt()` should follow it too, and the host should be able to change friendly fire and keep inventory during a game, and singleplayer needs the keep inventory switch too; also volume sliders, key rebinding, sensitivity, FOV and accessibility options)
115. [ ] patch: the block prompt also shows on teammates while friendly fire is off, because only the host knows the rule; sync `friendly_fire` to clients and hide it then (with 59)

## 6. More features (not needed to finish a run)
160. [ ] feature: taming and riding (feed donkeys, horses and huskies; ride donkeys and horses; husky follows or stays, attacks your target, warns of zombies, carries a small bag; tamed animals are knocked and revived; with 157)
162. [ ] feature: fox theft (a fast fox now and then steals any item from a player chest; drops it if hit or killed; burrows and takes it once no player sees it; model `assets/models/world/animals/Fox.gltf`; needs the chests of 37 and 157)
174. [ ] feature: more cooking (recipes from crops and other food; needs 172; not designed yet)
156. [ ] feature: traps and base defenses (bear trap, open and closed models in `assets/models/world/props`; with 37)
155. [ ] feature: backpacks and armor (backpack model added)
146. [ ] feature: rain (zombies hear less, lower visibility, open fires burn out faster)
147. [ ] feature: blood moon (stronger zombies, after each statue and rarely at random; with 138)
148. [ ] feature: compass and player markers (middle click, seen by everyone)
149. [ ] feature: popup hints for new players
153. [ ] feature: emotes (the 30 emote bubbles in `assets/models/ui/emotes`: faces, hearts, question, sleep and so on; they show above the head in `HeadPopupComponent` and replace the last popup or emote; how to pick one and for how long is not designed yet)

## 7. Bugs
159. [ ] patch: the `items` test suite failed two checks once in four runs (stack count after dropping 64, a pile 0.44 m off); find out if the game or the test is wrong. The two late joiner checks of `knock` mostly pass since 0.38.0 (players now appear after their level is built), but failed once in three runs in 0.39.0: the late joiner checks after a fixed 4 s, which is too early when it builds slowly
131. [ ] patch: update the `zombies` test suite to the tuned zombies: it expects a player 14 m behind not being noticed, the water attack check fails now and then, and the host script uses a freed zombie; "drops 1 meat" fails now and then too. In 0.41.0 "hears a swing and shrieks" failed as well (not compared against the older code). In 0.44.0, also without the raft change: "hears a swing and shrieks" and the water attack check failed, and the client role reports no checks. "night 3 brings zombies out" also fails now and then (probably a zombie that already ran closer than 9 m)
182. [ ] patch: the `forage` test "bushes slow zombies too" fails (0.41.0 too): find out if bushes really slow zombies or if the test is wrong
183. [ ] patch: the `death` test sometimes fails "alive client can't respawn" or "client respawned" (also without god mode): find out if the game or the test is wrong
189. [ ] patch: the `settings` test "never wrote the real settings file" fails on any computer where the game has saved its settings, because it only checks that the file is missing: compare its content before and after instead
137. [ ] patch: `tools/README.md` lists the `perf` suite, but `tools/test/run.py` has no entry for it (`perf.gd` is there; the part of the runner that times every `_process` is missing)
86. [ ] patch: late joiners don't see a revive that is already running (the reviver stands until the revive ends); `ReviveComponent` has no `request_state()` yet
88. [ ] patch: a carried player has no collision, so it passes through trees and walls in its carrier's arms (it is put down in front of the carrier, never inside a wall)
85. [ ] patch: items lying on a rock or tree that gets harvested may hang in the air (only a removed item wakes the items around it, `SettleComponent.wake()`)
64. [ ] patch: ignore the pause key while the main menu is open (closing the pause menu there captures the mouse)
63. [ ] patch: show the room id in the pause menu while hosting (after Play the host can't see or copy it anymore)
66. [ ] patch: use `screen_relative` instead of `relative` for mouse look in `camera_component.gd` (`relative` is scaled by the window stretch, so sensitivity changes with the window size)
46. [ ] patch: pause menu "Leave game" button that calls `MainGame.return_to_menu()` and closes the room (Quit closes the whole game; the host leaving should also be handled cleanly for clients)
50. [ ] patch: level changes in multiplayer: tell clients to load the new level, clear dropped items and structures in `EntityRoot` and spawn players only when they have it (`WorldStarter` starts one level per game)
49. [ ] patch: sync the cloud time offset so all players see the same clouds (they drift from each peer's own `TIME` now; `DayNightComponent.get_time()` is the same on every peer and could replace it)
98. [ ] patch: a pickaxe or any other wrong tool on a tree plays the punch sound (`tree_punch` is the weak hit sound)

## 8. Polish, tuning and testing
150. [ ] feature: ambient noises for the island, menu music and boss music (needs the files)
175. [ ] feature: fireflies and ambient particles such as falling leaves (local to each player, nothing synced)
45. [ ] patch: sand color near the shoreline in the terrain shader (then also use different footsteps on sand, see `FootstepComponent`)
111. [ ] feature: beaches (with 45)
47. [ ] patch: raise the arm while holding an item, as other players see it (the grip is right since 0.12.1, but the arm hangs down in idle; the local arm is already raised into view)
48. [ ] patch: stop the first-person held item clipping into walls
103. [ ] patch: nothing on screen shows that the stronger hit after a parry is ready, or how long it lasts
129. [ ] patch: other players don't see someone eat or drink (no clip for it)
130. [ ] patch: grass grows through campfires and later buildings (`Terrain.grass_filter` already keeps it off small plants; let it ask the structures too)
99. [ ] patch: out of breath only plays for the player itself, because stamina isn't synced
126. [ ] patch: zombies make no sound or effect when they enter or leave the water (a splash like the player's, `SwimSoundComponent`), and they don't hear a swimming player any differently; tune `swim_speed`, `drown_time`, `swim_damage_factor` and `swim_attack_speed` in `zombie.tres` by playing a chase through the water
124. [ ] patch: the zombie flinch is a full-body clip on the AnimationPlayer, so a running zombie's feet slide for `hit_time` (0.6 s) and it doesn't flinch during an attack or the scream; an AnimationTree with an upper-body one-shot (like the player's) would fix both
133. [ ] patch: sounds for hanging food on the stand and adding a log to a fire, if wanted (needs the files)
134. [ ] patch: check the sound levels of `bite`, `drink`, `campfire_start`, `fire_crackle` and `meat_cooked` in game (`volume_db` in their `SoundData`)
74. [ ] patch: tune the `SoundData` volumes by ear in `src/resources/sounds/` (set by measured loudness only; the 0.27.0 sounds too, and `HarvestEffectsComponent.fall_impact_time` on the tree)
96. [ ] patch: find a use for `cloth_rustle`, `slow_breathing` and `metal_clink`, or delete them
117. [ ] patch: tune zombies in the editor: the hit times, damage factors and speeds of the moves in `zombie.tres` (found from the arm swings in the clips, not seen), `emerge_speed`, `alert_speed` and the walk and run clip speeds on `ZombieAnimationComponent`, the glow, and whether `burrow_up` looks like coming out of the ground (it starts lying flat 1.2 m ahead; a sink into the ground may be needed)
132. [ ] patch: tune hunger, the food values, the eating pose (`_MOUTH_OFFSET` in `HeldItemComponent`) and the fire's light and flames by playing
163. [ ] patch: tune potions by playing: the health and `heal_time` in `health_potion_small.tres` and `health_potion_large.tres`, their chances in `barrel.tres` and `cardboard_box.tres`, the grip (`held_position`) and the drinking pose (`_DRINK_OFFSET`, `_DRINK_TURN` and `_GULP_TURN` in `HeldItemComponent`); they land with the stone sound until there is a glass sound file
176. [ ] patch: tune the big island by playing, in `src/resources/island_definitions/main_island.tres` (mountains, lakes, coast, forest size) and `map.tscn` (`trees_per_hectare`, rock and grave counts, `fog_density`, the rock color and heights in the ground material), and check the frame rate in a dense forest and from a peak
177. [ ] patch: the far trees swap to real ones at once at the tree distance; fade them if it is noticeable, and check they aren't too bright at night
158. [ ] patch: tune crystals by playing: the drop rates (`bonus_drops` in `barrel.tres` and `cardboard_box.tres`), the glow (`emission_energy_multiplier` in `crystal_material.tres`) and the grip (`held_position` and `held_scale` in `crystal.tres`); they land with the stone sound until there is a sound file of their own
179. [ ] patch: tune the plants by playing: counts, patches, slowing and food values (`src/resources/forage_definitions/`), the raw mushroom effects (`effect_definitions/`), the grips of the new items, and check whether plants popping in at 140 m (`view_distance`) is noticeable
180. [ ] patch: sounds of their own for picking plants, walking through bushes and starting an effect, if wanted (needs the files; picking uses `tree_leaves` and `footstep_grass` now)
181. [ ] patch: tune the isolated islands by playing: number, size and swim (`isolated_islands.tres`), hills and forest (`isolated_island.tres`), what a rare chest holds (`rare_chest.tres`) and whether the grass hides it, the size and color of the statue (`statue.tscn`)
184. [ ] patch: paddling makes no sound (needs a paddle sound file from the user; the raft uses the wood sounds when it is hit), and riders paddling with bare hands have no animation
185. [ ] patch: tune the raft by playing: its cost, size, height on the water and spots (`raft.tres`, `raft.tscn`), speeds and drag (`RaftMovementComponent`), the strength of bare hands (`RideComponent.hand_strength`), its health, the grip of the paddle (`held_position` in `paddle.tres`) and how far zombies reach over the edge (`EnemyAttackComponent.raft_reach`)
186. [ ] patch: a few isolated islands are much closer than `gap` says (17, 31 and 54 m on three of 449 islands over 100 seeds; a smaller `radius.y` doesn't help): `IsolatedIslands` measures from the outermost shore point in 240 directions, which seems to miss shallows of the main island
187. [ ] patch: from other peers the paddler sits about 0.4 m above the floor of the raft, and in first person looking down shows the stump where the own head is hidden (with 185)
188. [ ] patch: git tracks Godot's temporary library copies (`addons/nodetunnel/bin/~nodetunnel.dll` and the git plugin's `~libgit_plugin...dll`), so they show as deleted or changed when the editor closes or runs: untrack and ignore `~*.dll`
170. [ ] patch: tune the chat and names by playing: size and heights of the name tag and popup (`overhead_component.tscn`), how long lines and popups stay (`ChatLine`, `HeadPopupComponent`), the fling (`FLING_SPEED` in `player_commands.gd`), and test names, chat, kick and ban over the real relay
108. [ ] patch: tune day and night by eye (colours and energies on `SkyLightComponent` in `map.tscn`, the glow on `night_glow_component.tscn`; built without seeing it in the engine), and check how the moving sun's shadows look
73. [ ] patch: test tree chopping, rock mining, opening boxes and barrels, health, stamina, friendly fire, dying and respawning, swimming, drowning and towing, blocking and parrying (is the 0.4 s window fair with relay lag?), zombies (10 Hz sync for up to 40, attacks and parries with lag), the time of day for clients and late joiners, the knocked state, reviving, carrying, dropped item sync, the inventory (moving stacks fast, holding Q, refused actions), sounds, the stack label, picking plants and mushroom effects, eating and campfires (placing, stand, fuel, cooking, late joiners), the raft (steering lag, four riders, late joiners) over the real NodeTunnel relay (so far only tested with direct ENet host and client processes)
106. [ ] patch: test dropping, merging and joining late over the real relay (so far only against a simulation of its limits), and what happens when the host itself gets dropped by the relay
75. [ ] patch: remove the `TestResources` node from `map.tscn` once the resources can be gathered (the stone and scrap metal are already gone, meat comes from animals with 157, fish with 40; planks with 35)

## 9. Cleanup
51. [ ] patch: remove the leftover `.tscn*.tmp` files in `src/ui` and `src/core/main_game`
54. [ ] patch: report to NodeTunnel `relay-server` that reliable packets are acknowledged and then dropped under its rate limit
97. [ ] patch: delete `src/resources/sounds/player_hurt.tres`, `tree_cut.tres` and `tree_land.tres` (no longer used)
125. [ ] asset: rename the player hit clips to snake_case like the others (`Big Hit To Head.fbx` and so on) in the FileSystem dock, and update `source_file` in `player_retarget.tres` to match
121. [ ] patch: `zombie.tscn` carries its own copy of the player's model and skeleton (147 KB); move the model into one scene both use
122. [ ] patch: delete `assets/models/characters/characterMedium.fbx` if nothing else will use it (zombies use the player's model)
123. [ ] patch: the project settings call layer 2 "Player", but players are on layer 1 with the world; only the knocked hitbox is on 2 (zombies are on 3)
109. [ ] patch: delete or shrink the source of `night_sky.png` if the repo gets heavy (43 MB, 16384 x 8192; the game imports it at 8192 x 4096)

## Open design questions
- Core loop is not finalized.
- Currency: prices, and what else the Adventurer sells.
- World saving (135): how often the timed autosave runs.
- Ending vote: ties, and what is left to do for those who stay.
- Cyborg swarms: size, and how a statue fight restarts.
- Fishing minigame: not designed yet.
- Potion effects beyond healing.
