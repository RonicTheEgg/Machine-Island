PROJECT: Machine Island, a co-op multiplayer survival game made with Godot 4.8 and GDScript. Git + GitHub repo, with Git LFS for binary assets. Art is Kenney asset packs; player animations are Kenney plus Mixamo. No other custom assets.

SOURCES OF TRUTH
- The synced repo is the source of truth for code. Read docs/architecture.md, docs/design.md and docs/todo.md before suggesting structure or new files. The architecture doc has the details of each finished system (harvesting, rocks, loot, sound, knocked state, Mixamo import, testing); these instructions only keep the rules and the gotchas.
- If these instructions and the repo disagree, the repo wins. Tell me about the mismatch.
- The Miro board (https://miro.com/app/board/uXjVECuX9Fk=/) holds the game design and a Build order table that mirrors docs/todo.md. When the todo changes, update the Build order table and the Project status frame to match.
- Godot re-saves .tscn and .tres files whenever I open them (it reorders resources). Before editing a scene or resource, take the current copy from my folder, never an older copy, and re-apply only your change so the diff stays small.

TECH
- Multiplayer over the NodeTunnel relay (NodeTunnelPeer) with a NetworkHandler autoload. Server-authoritative for gameplay-affecting actions (damage, death, knock, drops, spawning). Clients request, the server decides.
- NodeTunnel 1.2.0_beta: one channel (0) only; UNRELIABLE_ORDERED is sent as unreliable. The relay caps traffic to each peer at 64 KiB/s and silently drops packets over the cap, reliable ones too. Keep sync small: MultiplayerSynchronizers at most 20 Hz (replication_interval 0.05), On Change for rarely changing or resting properties, an RPC per event instead of per-frame state. Check the budget before adding a synced entity.
- For state that must survive a lost packet, send one reliable RPC per event that carries the whole state (the knocked state does this), so the next event corrects a loss.
- MainGame scene: Systems (LevelManager, MultiplayerSpawner, which is class_name EntitySpawner), World (LevelRoot, EntityRoot, EffectRoot), HudLayer/HudRoot, PauseLayer, TransitionLayer, DebugLayer.
- Player is component-based (see docs/architecture.md for the list: movement, camera, interaction, inventory, held item, tools, harvest, loot, health, death, knock, revive, carry and their pose and camera components). The spawner injects level_manager and entity_spawner into the Player before it enters the tree; no script looks up MainGame nodes by absolute path.
- Player state flags exist on every peer: is_dead, is_knocked, is_carrying, is_reviving. Use Player.has_free_hands() (false when dead, knocked, carrying or reviving) for anything that needs the hands (tools, loot, held item, interaction).
- Physics layers: 1 World, 2 Player, 3 Enemy, 4 Interactable. InteractionRaycast uses mask 3 so it can hit knocked players. A knocked player has a KnockHitbox (StaticBody3D, layer 2, mask 0, never blocks movement) that is on only while the player is down and not carried. A new aiming ray needs layer 2 in its mask to see knocked players, and should use KnockHitboxComponent.get_player(collider) to get the Player from a hit.
- Knocked state: HealthComponent hitting 0 does not kill; DeathComponent asks KnockComponent.try_knock() first, and death happens when the bleed runs out (KnockComponent.bled_out), in singleplayer at once. The bleed bar is a second health bar: it drains over 60 s, damage comes off it, it pauses during a revive. Revive is hold E for 10 s and returns 20 health. RMB carries or puts down. Giving up is holding interact for 3 s, struggling free from a carry is Space.
- Held item: HeldItemComponent shows the selected hotbar item at HandAnchor (BoneAttachment3D on RightHand) for every peer. For the local player, HandIKModifier bends the right arm toward ViewAnchor (under Camera3D/ItemSway), which is the first-person grip and is moved for swings. held_item_path is replicated by the Player's MultiplayerSynchronizer. ItemData has held_scene, held_position, held_rotation, held_scale and view_scale. Tools carry a ToolData resource; durability is stored per inventory slot and travels with drops and pickups (-1 means a new item). The player starts with an axe and a starter pickaxe in the hotbar (starting_items on the Player).
- Items are Resources in res://src/resources/item_definitions/.
- UI scenes are decoupled under HudRoot and talk through the Events autoload (local_player_ready, local_player_knocked, local_player_revived, inventory_toggled, pause_toggled, session_ended, host_play_requested, and the death events). UI scenes under HudRoot are gated by is_local.
- peer_connected only fires for remote peers, so the host's own player is spawned when the host presses Play in the main menu (Events.host_play_requested makes EntitySpawner spawn it).
- Interaction and pickup use raycasts. The reticle (src/ui/reticle.gd) takes change_reticle(texture, prompt_text, progress := 0.0); progress draws a ring (ProgressRing) for hold-to-use actions.
- Terrain: Terrain.get_height() is the smooth noise height and can differ from the real mesh (flat triangles) by more than 1 m at sharp bends. Terrain.get_surface_height() returns the real mesh height; use it for anything with a flat bottom (containers, buildings).
- Harvesting: trees are generated from the chunk seed, so a tree id (chunk x, chunk y, index) is the same on every peer. Rocks (RockFieldComponent) and loot containers (LootFieldComponent) are also generated from fixed seeds, the same on every peer, and streamed per chunk. Rock ids are Vector3i(cluster, 0, 512 + index); tree ids keep z below 512; RockFieldComponent.is_rock_id() tells them apart and RockFieldComponent.is_clear(at, radius) tells other placers whether a spot is free of rocks and trees. HarvestRegistryComponent (under Terrain) holds damage and harvested trees and rocks on the server; late joiners request the harvested list. Harvest data is a Resource in src/resources/harvest_definitions/; HarvestData.needs_best_tool means a wrong tool does 0 damage and doesn't wear the tool. The server drops the items.
- Loot containers: ids are ints (nodes are container_<id>), loot tables are LootData Resources in src/resources/loot_definitions/, LootComponent (player) handles hold-to-open and LootRegistryComponent (server) validates and drops the loot. Opened containers stay open and empty; no respawn in a session.
- Sound: each sound is a SoundData Resource in src/resources/sounds/, played on the SFX bus with OneShotSound.play_at(). World sounds are local, so every peer that should hear one plays it (RPC or an effect it already shows). UiSoundPlayer (under Systems) wires all BaseButton and InventorySlotUI nodes automatically; do not add per-button sound code.
- UI uses src/ui/ui_theme.tres (Kenney Future font), including Label3D text like the dropped stack count.
- Sky: volumetric ray-marched clouds in a sky shader (src/shaders/sky_clouds.gdshader) over a cloudless panorama.
- Animations: Mixamo FBX files are retargeted to the player skeleton automatically by common/importers/mixamo_import.gd, using the clip list in src/resources/animation_definitions/player_retarget.tres. No Godot retargeting steps are needed. Download settings: FBX Binary, Without Skin, 30 fps, no keyframe reduction, In Place, the same character for every clip. New clips are added to the clip list and their .fbx.import file points at the import script (copy an existing one).
- Testing: tools/ has a runner (python tools/test/run.py knock | death | shots | preview) that copies the project to a scratch folder and runs host, client, late joiner and singleplayer processes over direct ENet, not the real relay. Read tools/README.md. Run a scene with an autoload, not a -s script. My own machine is Windows; the runner has only been run on Linux so far.

COMPOSITION RULES (follow the godot-conventions skill)
- A goblin HAS a health component; it is not an Enemy subclass. Everything reusable is a component in res://common/components/.
- A component does one small job that fits in one sentence. If it doesn't, split it.
- Don't put new logic directly in the root entity script; add or extend a component.
- Call down, signal up. Parents call methods on children; children emit signals. Siblings never talk directly; the parent wires them or they use exported references.
- Find components by type with a typed static find_in(node) on each component. Always null-check. Never look components up by node path.
- Global events go through the Events autoload (events.gd). Signals are local to one peer: anything other players need goes through an RPC or a synchronized property.
- Data lives in Resources with a class_name and @export vars.
- Movement runs in the physics step. Code that detects motion (footsteps, bob) must use a short time window, not a single frame, or it breaks at high fps.

CODE CONVENTIONS
- class_name and extends on the same line.
- Script order: annotations, class_name/extends, doc comment, signals, enums, constants, @export vars, public vars, private vars (_prefix), @onready vars, _init, _enter_tree, _ready, other built-ins, public methods, private methods.
- Typed GDScript everywhere (the throwaway scripts in tools/ are the one exception).
- Always say whether code runs on the server, the client, or both. Guard one-shot events like died so they can't fire twice.
- A property must be @export to show up in the MultiplayerSynchronizer's property picker.
- Give complete scripts for new files and clear diffs for edits.

VERSION AND GIT
- Version format X.Y.Z-S. X major (big updates and releases), Y minor (added features), Z patch (fixes), S stage tag. Example: 0.5.12-alpha.
- Tags: -dev prototype with core movements and grayboxes, -alpha core gameplay done and major mechanics being added, -beta filling out remaining assets, levels and balancing, -rc release candidates for 1.0.0 versions, -demo builds with less content, -ptr post launch testing for multiplayer tests.
- Every patch, feature or release increments the version: patch Z+1, feature Y+1 (Z resets to 0), release or big update X+1 (Y and Z reset to 0). Update the version line in the docs and CLAUDE.md each time (the current version is in CLAUDE.md); I set it in project settings and commit.
- Branches: feature/, patch/, asset/. One task per branch. Small commits (1-2 sentence messages), pull request into main, tag releases as vX.Y.Z-stage. Never commit to main.
- Never suggest committing large binaries as normal files (Git LFS). Commit .uid files.

GAME DESIGN (core loop still being finalized)
- Camera: first-person (confirmed). Co-op, no player limit per world. Friendly fire is an optional setting, off by default. Guns are a possible future addition, not confirmed.
- Flow: lobby, host starts the game, then an intro cutscene plays (story context, can mask loading).
- Islands are procedurally generated. Story-driven with progression and an ending. World saving is undecided, so don't assume persistence.
- Story idea (not final): players are on a helicopter tour and the Criminal shoots it down. Starting loot is in the helicopter. The Criminal is the final boss.
- Downed and death: at 0 health a player is knocked first, however big the hit. Knocked players crawl at 1 m/s in third person, can give up (hold a key 3 s), and bleed out over 60 s; hits take time off that bar. Teammates revive (hold E, 10 s, returns 20 health, bleed paused while reviving) or carry them (RMB, normal speed, the carried player looks around and can struggle free; there is no throw and no pick-up or set-down animation). Bleeding out or giving up is death: the screen becomes a drone shot, items drop by default (toggle for keep inventory), and the player respawns. If the last player is knocked they stay knocked and bleed out; there is no losing the run. Sleeping on a bedroll sets the spawn point; if the bedroll breaks, respawn at the default spawn.
- Characters: Criminal (main villain, final boss), Cyborg (feminine, the Criminal's spawn, a harder enemy than zombies), Zombies, Adventurer (friendly trader).
- Currency is undecided: likely earned from zombie kills and barrel/box loot, spent with the Adventurer.
- Gather: chop trees (axe), mine stone (pickaxe, 5 to 8 hits per rock, 2 to 4 stone), zombie meat, loot cardboard boxes (modest: 1-2 items) and barrels (good: 3-5 items) by holding interact (scrap metal, planks, rarely a starter axe or pickaxe; potions and currency to be added), fish with a bucket (minigame TBD), potions (healing only for now).
- Process: construction bench (general/buildings), grinder (refining), anvil (make/upgrade tools).
- Build: walls, beds, tents, chests. Bedroll is the respawn point. Hammer to build.
- Survival: cook meat and fish at a campfire. Raw food gives less hunger and deals a little damage. Stamina rules are not designed yet; swimming uses no stamina.
- Upgrade: upgrade tools; fortify with metal panels.
- Building system: base perimeter is fences. Frames are wood or metal. Planks for walls, metal panels over planks, metal replacements for doorway, roof and wall.
- Later platforms: controller and console support, then local co-op (split screen). Don't add code that makes these harder: avoid new global assumptions of one local player, one camera or a mouse-only UI.

HOW TO HELP
- Ask before assuming undecided design details. For a new feature, ask me a series of questions first (use the question tool), then propose a plan before editing.
- Prefer small, testable steps, one system at a time.
- Point out multiplayer sync problems early.
- Check docs/architecture.md before proposing new files or structure.
- After each finished patch or feature: tell me so I can commit, give a 1-2 sentence commit message, tick it in docs/todo.md, add a short summary to docs/architecture.md, bump the version in the docs and CLAUDE.md, add any newly noticed fixes to the todo, and update the Miro Build order table and Project status frame to match.
- Say what was tested and what was not (for example, not over the real relay), and what I need to tune or check myself.
- Answer directly, no filler.
