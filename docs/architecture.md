# Machine Island architecture

Godot 4.8 (Forward+, D3D12), GDScript. Version 0.44.8-dev. Last updated: 2026-12-28.

When this file disagrees with the code, the code wins. Add a short section here after each finished system. Known issues live in `todo.md`, design decisions in `design.md`.

## Versioning

Format `X.Y.Z-S`, set in project settings (`config/version`) and repeated at the top of each doc. Every patch, feature or release increments it.

| Part | Meaning                                  | Bump when                                  |
| ---- | ---------------------------------------- | ------------------------------------------ |
| X    | Major: big updates and releases          | a big update or a release                  |
| Y    | Minor: added features                    | a feature is finished (Z resets to 0)      |
| Z    | Patch: fixes                             | a patch is finished                        |
| S    | Stage tag: how complete and stable it is | the game moves to the next stage           |

| Tag      | Meaning                                              |
| -------- | ---------------------------------------------------- |
| `-dev`   | Prototype with core movements and grayboxes          |
| `-alpha` | Core gameplay done, major mechanics being added      |
| `-beta`  | Filling out remaining assets, levels and balancing   |
| `-rc`    | Release candidates for 1.0.0 versions                |
| `-demo`  | Builds with less content                             |
| `-ptr`   | Post launch testing for multiplayer tests            |

Example: `0.5.12-alpha`. Tag releases `vX.Y.Z-stage`.

## Project folders

Project root: `addons`, `assets` (Kenney files, Git LFS), `common`, `src`, `tools` (test scripts, hidden from Godot by `.gdignore`), `project.godot`, `export_presets.cfg`, `default_bus_layout.tres`.

Reusable code lives in `res://common`. Game-specific code lives in `res://src`. There is no `res://src/common`. In `common`, components and managers are each split into a `scenes` and a `scripts` folder.

```
common
- components
  - scenes    (one .tscn per component)
  - scripts   (one .gd per component, plus inventory_slot.gd)
- managers
  - scenes    (level_manager.tscn)
  - scripts   (level_manager.gd)
- multiplayer
  - core
    - autoload   (network_handler.gd, network_handler.tscn)
  - scripts      (multiplayer_spawner.gd, world_starter.gd, item_sync.gd, item_merger.gd, player_roster.gd, player_info.gd)
- scripts     (terrain.gd, sound_data.gd, one_shot_sound.gd)
- importers   (mixamo_import.gd, editor only)
```

| What                                                                                                                                                              | Location                                         |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ |
| Components (`AnimationComponent`, `BlockComponent`, `BlockPoseComponent`, `BlockSoundComponent`, `BlockViewComponent`, `BodyTurnComponent`, `BuildComponent`, `CameraComponent`, `CampfireStandComponent`, `CampfireUseComponent`, `CarriedFollowComponent`, `CarryComponent`, `CarryPoseComponent`, `ChunkAnchorComponent`, `CookingComponent`, `CookingViewComponent`, `CrawlComponent`, `DamageShrinkComponent`, `DayNightComponent`, `DeathCameraComponent`, `DeathComponent`, `DeathDropComponent`, `DeathPoseComponent`, `DrownComponent`, `EatComponent`, `FallDamageComponent`, `FallRecoveryComponent`, `FallWindComponent`, `FarTreesComponent`, `FireViewComponent`, `FloatComponent`, `FootstepComponent`, `ForageComponent`, `ForageFieldComponent`, `ForageRegistryComponent`, `ForageableComponent`, `FuelComponent`, `GodModeComponent`, `GraphicsLevelComponent`, `HandIKModifier`, `HarvestComponent`, `HarvestEffectsComponent`, `HarvestRegistryComponent`, `HarvestableComponent`, `HealOverTimeComponent`, `HealthComponent`, `HealthRegenComponent`, `HeartbeatComponent`, `HeldItemComponent`, `HungerComponent`, `HurtEffectsComponent`, `ImpactSoundComponent`, `InteractionComponent`, `InteractionController`, `InventoryActionsComponent`, `InventoryComponent`, `InventoryControlsComponent`, `InventorySyncComponent`, `KnockCameraComponent`, `KnockComponent`, `KnockControlsComponent`, `KnockHitboxComponent`, `KnockPoseComponent`, `KnockShapeComponent`, `LookModifier`, `LootComponent`, `LootFieldComponent`, `LootRegistryComponent`, `LootableComponent`, `LureComponent`, `MeleeComponent`, `MovementComponent`, `NightGlowComponent`, `PaddlePoseComponent`, `RaftMovementComponent`, `RaftSeatsComponent`, `RespawnComponent`, `ReviveComponent`, `RevivePoseComponent`, `RideComponent`, `RockFieldComponent`, `SettleComponent`, `SkinComponent`, `SkyLightComponent`, `SpawnPointComponent`, `StackLabelComponent`, `StaminaComponent`, `StateSoundComponent`, `StatueFieldComponent`, `StatusEffectComponent`, `StructureBreakComponent`, `SwimComponent`, `SwimPoseComponent`, `SwimSoundComponent`, `ToolComponent`, `UndergrowthComponent`, `UnderwaterSoundComponent`, `ViewMotionComponent`, `VisualSmoothingComponent`, `VoiceComponent`, `WaterComponent`, `WorldSeedComponent`; enemies: `BodyVariationComponent`, `EnemyAttackComponent`, `GraveFieldComponent`, `ItemPusherComponent`, `LootDropComponent`, `NoiseMakerComponent`, `SensesComponent`, `StepSoundComponent`, `WalkerComponent`, `WeaponHolderComponent`, `ZombieAnimationComponent`, `ZombieBrainComponent`, `ZombieDrownComponent`, `ZombieSpawnerComponent`, `ZombieSwimComponent`, `ZombieVoiceComponent`) | `res://common/components/scenes/` and `scripts/` |
| Managers (`LevelManager`)                                                                                                                                         | `res://common/managers/scenes/` and `scripts/`   |
| `NetworkHandler` (autoload)                                                                                                                                       | `res://common/multiplayer/core/autoload/`        |
| `multiplayer_spawner.gd`, `world_starter.gd`                                                                                                                                          | `res://common/multiplayer/scripts/`              |
| Chat and commands (`chat_system.tscn`) | `res://src/core/chat/` |
| Player profile (`player_profile.gd`) | `res://src/resources/settings/` |
| Terrain script                                                                                                                                                    | `res://common/scripts/terrain.gd`                |
| Island shapes (`island_shape.gd`, `isolated_islands.gd`, `main_island.tres`, `isolated_islands.tres`, `isolated_island.tres`) | `res://common/scripts/`, `res://src/resources/island_definitions/` |
| Player script and scene                                                                                                                                           | `res://src/gameplay/player/`                     |
| Interactables (one `.tscn` per item, named like its `.tres`)                                                                                                                    | `res://src/gameplay/interactables/`              |
| Inventory UI, slot UI, inventory hint, reticle, health bar, hunger bar, stamina bar, effect list, day label, underwater filter, damage flash, death screen, knocked HUD, main menu, pause menu                                                                                                             | `res://src/ui/`                                  |
| Item and tool data scripts and resources (`item_data.gd`, `tool_data.gd`, `food_data.gd`, `log.tres`, `starter_axe.tres`, `starter_pickaxe.tres`, `unarmed.tres`)                                                                                                  | `res://src/resources/item_definitions/`          |
| Structures players build (`structure.gd`, `campfire.tscn`, `raft.tscn`) | `res://src/gameplay/structures/` |
| Build data (`build_data.gd`, `item_cost.gd`, `campfire.tres`, `campfire_stand.tres`, `raft.tres`) | `res://src/resources/build_definitions/` |
| Harvest data (`harvest_data.gd`, `tree.tres`, `rock.tres`)                                                                                                                      | `res://src/resources/harvest_definitions/`      |
| Loot data (`loot_data.gd`, `loot_entry.gd`, `bonus_drop.gd`, `cardboard_box.tres`, `barrel.tres`, `rare_chest.tres`) | `res://src/resources/loot_definitions/` |
| Wild plants (`forage_data.gd`, one `.tres` per kind) | `res://src/resources/forage_definitions/` |
| Status effects (`status_effect_data.gd`, `mushroom_*.tres`) | `res://src/resources/effect_definitions/` |
| Rules the host sets (`game_rules.gd`, `game_rules.tres`) | `res://src/resources/` |
| Mixamo retarget data (`retarget_profile.gd`, `retarget_clip.gd`, `player_retarget.tres`) | `res://src/resources/animation_definitions/` |
| Import script for Mixamo FBX files (`mixamo_import.gd`) | `res://common/importers/` |
| Player animations (Kenney `.glb`, Mixamo `.fbx`) | `res://assets/animations/entities/player/` |
| Zombie animations (Mixamo `.fbx`) | `res://assets/animations/entities/zombies/` |
| Zombie script and scene (`zombie.gd`, `zombie.tscn`) | `res://src/gameplay/enemies/` |
| Enemy data (`enemy_data.gd`, `melee_move.gd`, `zombie.tres`) | `res://src/resources/enemy_definitions/` |
| Zombie skins (`zombie_a_material.tres`, `zombie_c_material.tres`) | `res://assets/models/characters/enemies/` |
| Trees, stumps, rocks and containers (`tree.tscn`, `tree_stump.tscn`, `rock_a.tscn` to `rock_c.tscn`, `box.tscn`, `box_large.tscn`, `barrel.tscn`, `grave.tscn`)                                                                                                                  | `res://src/levels/level_objects/`               |
| Effects (`wood_chips.tscn`, `stone_chips.tscn`, `stone_burst.tscn`)                                                                                                                                        | `res://src/gameplay/effects/`                   |
| Sounds (one `SoundData` `.tres` per sound)                                                                                                                         | `res://src/resources/sounds/`                   |
| Voices (`VoiceData`: `male.tres`, `female.tres`)                                                                                                                   | `res://src/resources/voices/`                   |
| Sound files (trimmed `.ogg`, by group: `player`, `combat`, `trees`, `items`, `knocked`, `water`, `zombie`, `block`, `build`)                                       | `res://assets/audio/sfx/`                       |
| Sky material (`sky_clouds_material.tres`: cloud shader, panorama, noise textures)                                                                                  | `res://src/resources/environment/`              |

## Networking

- Multiplayer runs over the NodeTunnel relay (`NodeTunnelPeer`, addon `1.2.0_beta`). One code path serves singleplayer and multiplayer; scripts check `NetworkHandler.using_multiplayer` before using multiplayer APIs.
- `MultiplayerSpawner` (`multiplayer_spawner.gd`, `class_name EntitySpawner`, in `Systems`) uses a custom `spawn_function` (`_spawn_entity`) for players and zombies (`spawn_zombie()`, which adds the zombie directly in singleplayer). Items go through `ItemSync`. Spawn Path is `EntityRoot`, Spawn Limit 0. Its one Auto Spawn List entry is the player scene. `get_entity_root()` returns the spawn path node (`EntityRoot`).
- `WorldStarter` starts the world and spawns each player once its peer has built the level, see World start and seed. `EntitySpawner` frees a player on disconnect. Clients can join before or after Play.
- World items are kept the same by `ItemSync`, see World item sync. `EntitySpawner.spawn_dropped_item()` and `remove_world_item()` pass on to it.
- Player authority comes from the node name (the peer id). `Player` sets `is_local` from it.
- No script looks up `MainGame/...` by absolute path. A spawned player can't have exported references to scene nodes, so whoever spawns it injects them before it enters the tree: `EntitySpawner._spawn_entity` (multiplayer, every peer) and `LevelManager._init_player` (singleplayer, using its exported `entity_spawner`) set `Player.level_manager` and `Player.entity_spawner`. Components reach the spawner through `parent.entity_spawner`.
- Late joiners call `ItemSync.request_state()` after the level loads (`LevelManager.has_level()`, or awaiting `LevelManager.level_loaded`) and get every item, also moved and removed level items.
- TODO: lobby flow and the start-game cutscene.

### NodeTunnel transport and relay limits

Read from the NodeTunnel plugin and `relay-server` source (Dec 2026). The hosted relay may be configured differently, but these are its defaults.

- Every packet goes client → relay → host (or host → relay → client). With the high-level API's server relay (`is_server_relay_supported()` is true), traffic between two clients also passes through the host, so the host receives the sync traffic of every client.
- `NodeTunnelPeer` has one channel (0). `set_transfer_channel()` with anything else only warns. Transfer modes are `RELIABLE` (reliable and ordered) or unreliable; `UNRELIABLE_ORDERED` is sent as plain unreliable. Don't rely on channels or on unreliable ordering.
- Reliability is per hop: the relay acknowledges a reliable packet as soon as it receives it, then sends it on to the target.
- The relay caps what it sends to each peer at 64 KiB/s, counted in 250 ms windows (16 KiB per window), plus about 32 bytes of overhead per packet. Over the cap it silently drops packets to that peer, **reliable ones included**, and the sender never resends them because they were already acknowledged. After more than 20 dropped reliable packets (one is forgiven per second) the relay ends that peer's session with error 401, "Session limit reached". It ignores the peer from then on, and the peer may never hear about it. There is also a 2 MB/s cap across the whole relay and daily caps.
- So keep sync traffic small. This is what made dropped items vanish in multiplayer: the player synchronizer sent every property every rendered frame, the host's budget filled up, and the relay dropped client drop RPCs.
- Sync budget rules:
  - `MultiplayerSynchronizer`s use a `replication_interval` of at most 20 Hz (`0.05`); the player uses `0.05`. World items have none.
  - On Change (`2`) with a `delta_interval` is only for properties that rarely change (`held_item_path`). It is sent reliably, so every lost update counts towards the 20 that end a session. Never use it for something that moves.
  - Remote players look smooth at 20 Hz because `VisualSmoothingComponent` eases between updates.
  - Every new synced entity adds to every peer's budget. Check the rates before adding one, and prefer one RPC per event over syncing state every frame.
- `disconnect_peer()` (used by `NetworkHandler.kick_peer()`) asks the relay to kick the peer and only works on the host.

### World start and seed

One seed decides the terrain, coast, trees, grass, rocks, containers, graves, wild plants and the spawn point. In multiplayer no level exists before the host presses Play; singleplayer starts right away.

- `GameRules.world_seed` is the text the host typed. `pick_seed()` turns it into a number from 0 to `MAX_SEED` (31 bits): a number stays itself, other text is hashed, empty is random. Singleplayer has no field yet, so it is random. The seed is printed to the console ("world seed: ...") and shown nowhere else.
- `WorldStarter` (in `Systems`, every peer): on `Events.host_play_requested` the host picks the seed, sends it to everyone and loads the level with it. A client asks for the seed every 2 s until the host answers, builds the level, then reports that it is ready until its player appears. The host spawns a player only then, once per peer. `Events.world_started` fires on every peer just before building, which freezes the game for a moment.
- `NetworkHandler.world_peers` (server): the clients that have built the level. **Nodes of the level send to these with `rpc_id()`, never with `.rpc()`**, because a peer that is still building doesn't have the node. What such a peer missed it asks for with `request_state()`.
- `WorldSeedComponent` (in the level): `LevelManager` calls `apply(seed)` before the level enters the tree, so everything is built once. A new generator needs its seed set there. Seed 0 is the island the editor shows.
- `SpawnPointComponent` (in the level, every peer): moves `PlayerSpawn` to flat land near the middle (up to 40 m from it on 60 tested islands), 5 m clear of trees. Rocks, loot and graves then keep clear of the marker, so it may use the terrain and trees but not them. `followers` moves the test items along (todo 75).
- Spawn spots (multiplayer): 16 around the marker, 8 at 1.5 m and 8 at 3 m, the outer ones put on the ground. The server gives each player the lowest free one (`EntitySpawner`, `Player.spawn_spot`, sent once with the spawn). `LevelManager.place_player_at_level_spawn()` takes the next free spot while someone stands on it. The owner places itself, so two players who respawn in the same moment can still choose the same free spot if theirs is taken.
- A world has about 60 to 110 graves, 110 containers, 3 to 12 rare chests and 500 rocks, depending on how much flat ground there is.

### NetworkHandler

`network_handler.gd` (`extends Node`) is the connection layer between the game and the NodeTunnel relay. It is an autoload, registered from `network_handler.tscn`, and it is not placed in `MainGame`. It runs on every peer. It only opens and manages the connection and reports results through `Events`. Spawning and despawning players is handled by `MultiplayerSpawner`.

- `using_multiplayer` (exported, set to true in the scene) turns online play on. When it is false, `_ready()` returns before anything else, no peer is created, and the game runs as singleplayer.
- `state` (`OFFLINE`, `AUTHENTICATING`, `READY`, `HOSTING`, `JOINING`, `IN_ROOM`) tracks the connection. `can_start_room()` is true only in `READY`.
- `_ready()` (multiplayer only) connects `multiplayer.server_disconnected` and calls `_connect_to_relay()`, which creates the `NodeTunnelPeer`, connects its `error`, `authenticated`, `room_connected` and `forced_disconnect` signals, connects to the relay (`RELAY_ADDRESS`, `APP_ID`), and assigns the peer to `multiplayer.multiplayer_peer`. On `authenticated` it emits `Events.relay_authenticated`.
- `start_server()` hosts a public room; `start_client(room_id)` joins one. Both refuse (warning) unless `can_start_room()`. On `room_connected` it emits `Events.room_hosted(room_id)` or `Events.room_joined(room_id)` depending on which was requested.
- On a NodeTunnel `error` it emits `Events.network_error(message)`. A failed host or join goes back to `READY`; a failed authentication goes to `OFFLINE`.
- Mid-game disconnects end the session: NodeTunnel `forced_disconnect` (the relay kicks everyone when the host leaves), `multiplayer.server_disconnected` (clients), or the peer status reading `CONNECTION_DISCONNECTED` while `IN_ROOM` (checked in `_process`, since NodeTunnel has no signal for a dropped relay connection; covers the host too). Each goes through `_request_end_session(reason)`, which is guarded by `_ending` so it runs once and is deferred so the peer is never closed inside its own callback. `_end_session()` closes the peer, emits `Events.session_ended(reason)` (or `network_error` if no room was open yet), and reconnects to the relay with a fresh peer. The reason is kept for `take_disconnect_reason()`.
- `MainGame` listens for `Events.session_ended` and calls `return_to_menu()`: unpauses, frees the mouse and reloads the game scene, so the world and every player are rebuilt from scratch and the main menu shows again.
- The host and its clients send each other one small unreliable beat per second. After 10 s of silence the session ends, because the relay can drop a peer without telling it. An error while in a room ends the session too: the relay only sends one right before it drops the peer.
- `leave_session(reason)` leaves the room on purpose and shows the reason in the menu.
- `kick_peer(id)` asks the relay to kick a peer (host only, NodeTunnel 1.2.0). It doesn't tell the peer why, so use `PlayerRoster.kick()` for players.
- `peer` stays null in singleplayer, so `start_server()` and `start_client()` must only be called when `using_multiplayer` is true. The main menu hides itself otherwise.

## Scene structure

```
MainGame
- Systems
  - LevelManager
  - MultiplayerSpawner
  - ItemSync
  - ItemMerger
  - ZombieSpawner   (ZombieSpawnerComponent)
  - WorldStarter
  - PlayerRoster
  - ChatSystem      (ChatAnnouncer, ChatCommands with ModerationCommands, WorldCommands, PlayerCommands)
  - UiSoundPlayer
- World
  - LevelRoot
  - EntityRoot
  - EffectRoot
- HudLayer
  - HudRoot
    - UnderwaterFilter
    - DamageFlash
    - HealthBar
    - HungerBar
    - EffectList
    - StaminaBar
    - DayLabel
    - PlayerList
    - Inventory
    - DeathScreen
    - ChatBox
    - MainMenu
- PauseLayer
  - PauseRoot
    - PauseMenu
- TransitionLayer
  - TransitionRoot
- DebugLayer
  - DebugRoot
    - DebugTextOverlay
```

Each layer is a `CanvasLayer` with a full-screen `Control` root. `PauseMenu` is `src/ui/pause_menu.tscn` and `DebugTextOverlay` is `src/debug/text_overlay/debug_text_overlay.tscn`. `TransitionRoot` is empty for now.

Map scene (loaded under `LevelRoot`):

```
Map
- PlayerSpawn
- Terrain               (Node3D, terrain.gd, @tool)
  - StaticBody3D        (the script adds the CollisionShape3D)
  - HarvestRegistryComponent
  - RockFieldComponent
  - LootFieldComponent
  - LootRegistryComponent
  - GraveFieldComponent
  - WaterComponent
  - FarTreesComponent
  - ForageFieldComponent
  - ForageRegistryComponent
- WorldEnvironment
- DirectionalLight3D     (the sun and the moon)
- DayNightComponent
- SkyLightComponent
- GraphicsLevelComponent
- WorldSeedComponent
- SpawnPointComponent
```

The terrain script also creates nodes at runtime without an owner, so they are not saved into the scene: `Water`, `GroundChunks/chunk_X_Z`, `FarTreeChunks/chunk_X_Z`, `TreeChunks/chunk_X_Z`, `RockChunks/chunk_X_Z`, `LootChunks/chunk_X_Z`, `GraveChunks/chunk_X_Z`, `ForageChunks/chunk_X_Z`, and `GrassChunks/chunk_X_Z`.

## Player and components

```
Player (CharacterBody3D, in EntityRoot)
- Root                   (visual model: Skeleton3D, characterLargeMale, NightGlowComponent)
- CollisionShape3D
- Components             (AnimationComponent, CameraComponent, MovementComponent,
                          SkinComponent, InventoryComponent, InventorySyncComponent, InventoryActionsComponent,
                          InventoryControlsComponent, InteractionController,
                          VisualSmoothingComponent, HeldItemComponent, ToolComponent,
                          ViewMotionComponent, BodyTurnComponent, HarvestComponent, LootComponent,
                          FootstepComponent, HealthComponent, HealthRegenComponent, HealOverTimeComponent,
                          StaminaComponent,
                          SwimComponent, SwimPoseComponent, DrownComponent,
                          FallDamageComponent, MeleeComponent, HurtEffectsComponent, DeathComponent,
                          RespawnComponent, DeathPoseComponent, DeathCameraComponent, DeathDropComponent,
                          KnockComponent, KnockControlsComponent, KnockCameraComponent (+ Orbit camera),
                          CrawlComponent, KnockPoseComponent, KnockShapeComponent, CarriedFollowComponent,
                          ReviveComponent, RevivePoseComponent, CarryComponent, CarryPoseComponent,
                          KnockHitboxComponent, VoiceComponent, StateSoundComponent, SwimSoundComponent,
                          HeartbeatComponent, FallWindComponent, UnderwaterSoundComponent,
                          BlockComponent, BlockPoseComponent, BlockSoundComponent, BlockViewComponent,
                          NoiseMakerComponent, ItemPusherComponent, HungerComponent, EatComponent,
                          BuildComponent, CampfireUseComponent, RideComponent, ForcedMoveComponent, GodModeComponent,
                          OverheadComponent (+ NameTagComponent, HeadPopupComponent))
- AnimationPlayer
- CameraRoot             (yaw/pitch pivot)
  - Camera3D
    - InteractionRaycast (RayCast3D, 4 m forward from the camera, mask 7: world, knocked players, enemies)
    - ItemSway         (moved by ViewMotionComponent)
      - ViewAnchor     (where the local player's hand is held)
      - GuardRight, GuardLeft  (where both hands go while blocking)
- MultiplayerSynchronizer
- AnimationTree
- GUI                    (Node)
  - Reticle              (Control, the only child)
```

- The camera is first-person.
- `Player` sets `is_local` and authority, holds the injected `level_manager` and `entity_spawner`, tracks `is_inventory_open` from `Events.inventory_toggled`, and places itself at the level spawn. The local player emits `Events.local_player_ready(self)` (deferred, so HUD scenes later in the tree are ready); the HUD binds to it from there.
- `CameraComponent`: mouse-look rotates the whole `Player` on yaw and `CameraRoot` on pitch. It and `KnockCameraComponent` read `screen_relative`, because `relative` is scaled by the window stretch. Ignores the mouse while the inventory is open, while paused (`Events.pause_toggled`), dead or knocked.
- `MovementComponent` (`_physics_process`, controlling peer only): gravity, jump, walk and sprint from input, then `move_and_slide()`. Emits `landed(speed)` when it touches the ground. Position is synced by the `MultiplayerSynchronizer`.
- Player `MultiplayerSynchronizer`: `replication_interval` and `delta_interval` 0.05 (20 Hz). Position, rotation, `CameraRoot:rotation` (look pitch) and the three blend amounts are Always; `held_item_path` is On Change.
- `ViewMotionComponent` (`_process`, local player only, visual, not synced): moves `Camera3D` and `ItemSway` around their rest pose. `CameraComponent` still owns the look direction (`CameraRoot` and the body's yaw), and `HeldItemComponent` moves `ViewAnchor` for swings, so the three never write to the same node.
  - Bob follows the distance walked on the ground, two dips per cycle. Sway, strafe tilt, landing and swing kicks go through springs that run in fixed small steps, so they feel the same at any frame rate. Sprinting widens the FOV by 6 degrees.
  - `ToolComponent` calls `play_swing()` for the kick when a swing lands. `camera_strength` and `item_strength` scale everything; 0 turns it off.
- `AnimationComponent` (`_process`, controlling peer only): blends the Run, Walk and Jump amounts from the movement state. The blend amounts are synced. `play_swing(duration, punch)` fires the `Attack` or `Punch` one-shot in the AnimationTree, scaled to the duration and filtered to the upper body, so the legs keep walking or jumping. `play_hit(big)` fires the `Hit` one-shot (same filter) with the `HitPick` transition set to `big_head` or a random one of the other six hit clips.
- `VisualSmoothingComponent`: on peers that don't control the player, makes `Root` (the visual model) `top_level` and eases it toward the synced body transform each frame (position lerp, rotation slerp, frame-rate independent; snaps past `snap_distance`). Removes the snapping of remote players between network updates. Visual only; collision uses the synced body. Does nothing for the local player or in singleplayer. `yaw_offset` turns the model away from the synced yaw (set by `BodyTurnComponent`).
- Every component has a typed `static func find_in(node) -> ComponentType`, one line: `return ComponentFinder.find(node, ComponentType) as ComponentType`. `ComponentFinder` (`common/scripts/component_finder.gd`) looks at the node's children, then its `Components` node, and only then the whole subtree (models included, slow), and returns the first match or null. Callers must null-check. Components are always looked up with `find_in()`, never by node path. Don't call it every frame for something that doesn't change: cache it, like `InteractionController` does per collider.
- `GUI` holds only the `Reticle`. Everything else on screen lives under `HudRoot`.

### Remote head look

Visual only, on peers that don't control the player. The local player and singleplayer are unchanged.

- The only new synced property is `CameraRoot:rotation`, on Always: 16 bytes per update, so about 320 B/s per player to each peer (0.5% of the relay cap). It sits in the same packet as the position. On Change would send a separate reliable packet per update while looking around. Left and right need no extra sync, because the body's yaw already is the look yaw.
- `LookModifier` (`SkeletonModifier3D` under `Root/Skeleton3D`, after `HandIKModifier`) bends `UpperChest`, `Neck` and `Head` towards `look_source` (`CameraRoot`), on top of the playing animation. `reached` is how much of the bend each bone has (0.25, 0.6, 1.0), so the arms and the held item tilt by a quarter. Looking 90 degrees up or down shows as `max_pitch` (60), smaller angles scale along.
- `BodyTurnComponent` makes the body trail the look direction by at most `max_angle` (50 degrees). It catches up slowly while standing (`standing_speed`) and fast while moving or swinging (`moving_speed`). It passes the angle to `VisualSmoothingComponent.yaw_offset` and turns the `LookModifier` on for remote players.
- `ToolComponent` calls `BodyTurnComponent.face_look()` on each swing, so a swing goes where the player looks.
- The host can read a player's aim from `CameraRoot` (for tree chopping). It is up to one sync interval plus latency old, and not validated.
- Known: there is no turn-on-the-spot animation, so the feet slide while the body catches up.

## Health and damage

Server-authoritative. Only events are sent, nothing is synced per frame.

- `HealthComponent` (anything that can be hurt; on the Player now, enemies later). The server changes the health with `apply_damage()`, `heal()` and `restore()`; on clients they do nothing. Every change is one reliable RPC with the new health, so a lost packet is fixed by the next one. `health_changed` and `damaged(amount, kind)` fire on every peer. `kind` is a `DamageKind` (`HIT`, `FALL`, `DROWN`, `HUNGER`, `POISON`) and only picks the effects; `FallDamageComponent` and `DrownComponent` pass theirs, `DeathComponent.kill(kind)` too. `died` fires on the server only, once, until `restore()`. Late joiners ask for the health when the node appears.
- `FallDamageComponent`: the owning peer gets `MovementComponent.landed` and reports hard landings. The server works out the damage between `safe_speed` (11 m/s, about 6 m) and `deadly_speed` (22 m/s, about 25 m). The speed is not verified, because clients move themselves.
- `MeleeComponent`: like `HarvestComponent`, but for anything with a `HealthComponent`. The owning peer checks the raycast when the swing lands and sends the body's path. The server accepts one hit per accepted swing, within `reach + reach_slack`, and applies `ToolData.damage`. It will also hit enemies once they have a `HealthComponent`. The attacker shows no hit of its own, because only the server knows if friendly fire is on.
- `GameRules` (`game_rules.tres`): rules the host picks. The main menu's switch and `MeleeComponent` use the same loaded resource, so nothing has to be passed around. Only the host's copy counts; it is not synced or saved. Holds `friendly_fire` and `keep_inventory`.
- `HealthRegenComponent` (server): `delay` 8 s without damage, then 1 health every `seconds_per_health` (3) up to `limit` (half). One packet per point, only while healing.
- `HurtEffectsComponent`: the hurt voice (or `hurt_fall` for fall damage, nothing for drowning) on every peer and `ViewMotionComponent.play_hurt()` for the local player. On the other peers a `HIT` also plays the flinch (`AnimationComponent.play_hit()`, the big one at `big_hit_share` 20% of the maximum health or more), except while dead, knocked, carrying or swimming. The local player gets no flinch, because it bends the head into the camera. A hit that brings the health to 0 plays no hurt sound, because the knock or the death plays its own.
- `HealthBar` and `DamageFlash` (`src/ui/`, under `HudRoot`) bind on `Events.local_player_ready`. The bar covers the left half above the hotbar; the right half is the `HungerBar`. `is_creature` off (structures) means no flesh sound and no block prompt. The health bar is two bars: `Trail` behind `Bar`. Lost health stays white for `trail_delay` before it goes, and healing shows green before the red fills up to it. Looks: the `HealthBarFront`, `HealthBarLoss` and `HealthBarGain` type variations in `ui_theme.tres`.

### Hunger and eating

- `HungerComponent` (Player). The server counts it down (100 in `full_time` 900 s, `sprint_factor` 2 times as fast while the synced position moves faster than 6.5 m/s) and tells only the owner, one small reliable packet per point. Other peers don't know it. It stands still while knocked or dead and is full after a respawn.
- Below `hungry_share` (25%) `HealthRegenComponent` stops. At 0 it takes 2 health every 4 s, down to `starve_limit` (10). `DamageKind.HUNGER` (also raw food) plays no voice, jolt or flinch and makes no noise for zombies.
- `FoodData` (`ItemData.food_data`): hunger, health (negative for raw food, which never takes the last health), `heal_time` (0 gives the health at once), eat time, `is_drink`, and what it cooks into. New food needs no code. `random_effects`: the server picks one of them when it is eaten, see Status effects.
- `EatComponent`: with food in hand the `block` key eats instead of blocking (`ToolComponent.has_food()`). The owner runs the hold and requests the `eat` action (see Inventory authority); the server checks it, takes the food and applies it. `bite_sound` plays with each of the 4 bites of the hold, halfway through each (`HeldItemComponent.EAT_BITES`, `get_bite_time()`), on every peer: the owner sends one unreliable RPC per bite to the server, which plays it and passes it on.
- Potions are food too (`health_potion_small.tres`, `health_potion_large.tres`): no hunger, `heal_time` 5 s and `is_drink`, which tips the bottle, says "Hold to drink" and plays `drink_sound` instead of the bites. A new healing drink needs no code.
- `HealOverTimeComponent` (server): `add(amount, duration)` gives health in bits, every `interval` (0.5 s), so a potion costs 10 small packets per peer. A second one adds to what is left. Damage doesn't stop it; `HealthComponent.died` (also when knocked) does.

### Stamina

Runs only on the peer that controls the player, like movement. Nothing is sent or synced, so it costs no relay traffic, and the host can't check it (it can't check the movement either). On other peers the component stays full; don't read it there.

- `StaminaComponent` (owner, physics step): `stamina`, `drain()`, `restore()` and `can_spend()`. It refills at `refill_rate` (20 per second) after `refill_delay` (1 s) without a drain, also while knocked. At 0 it is `is_exhausted` until `recover_share` (20%) is back. `DeathComponent.respawned` fills it up. Signals: `stamina_changed`, `exhausted_changed`.
- `MovementComponent` spends `sprint_stamina_cost` (10 per second) while sprinting. `sprinting` is now only true while the player also moves and `can_spend()` allows it. Other players see an exhausted player walk through the synced blend amounts.
- Something that tires the player by choice asks `can_spend()` first. Something that tires them regardless (deep water, `SwimComponent`) just calls `drain()` every step and checks for `stamina` 0.
- `StaminaBar` (`src/ui/`, under `HudRoot`): a small bar between the reticle and its prompt. Binds on `Events.local_player_ready`, fades out while the stamina is full (the root's alpha), hidden while knocked or dead, darker while exhausted. Its looks are the `StaminaBar` type variation in `ui_theme.tres`.

### Blocking and parrying

Only events are sent: one reliable RPC per guard change and one per stopped hit. The owner pays the stamina, the server decides what a hit does.

- `BlockComponent` (Player): `state` is `DOWN`, `RAISED`, `TAPPED` (let go inside the parry window, which stays open) or `STAGGERED`, the same on every peer, with `Player.is_blocking` and `is_staggered`. The owner reads the `block` action and changes its own state at once. The server runs its own parry window from the moment the request arrives, so lag moves the window but doesn't shorten it.
- `receive_hit(damage, attacker)` (server) returns the damage that gets through. `MeleeComponent` calls it before `apply_damage()`; every other melee attacker (zombies) has to do the same. Falls and drowning don't. `attacker_parried(attacker)` is for staggering enemies; nothing connects to it yet.
- The owner gets the result by reliable RPC and drains or gives back its stamina. If a block empties it, the owner reports the broken guard. Each peer ends the stagger by itself.
- `take_counter()` (server): the multiplier of the next hit after a parry, used up by the next hit on anything with health.
- `parry_rest` keeps repeated key presses from being a free permanent parry. A parry that the server reports just after the owner paid for a miss is paid back.
- `Player.can_swing()` is `can_use_tools()` without a raised or broken guard. A swing that reaches the server lowers the guard there, in case that packet got lost.
- `block` and `carry` are both on the right mouse button, as two actions. A press that picks up or puts down a knocked player never raises the guard.
- `BlockPoseComponent` (every peer): the `Block` blend (tool or unarmed, `BlockTool`) and the `Parry` one-shot at the end of the AnimationTree, filtered to the upper body. The local player gets a copy of the tree that only moves the fingers, because the clips bend the head into the camera.
- `BlockViewComponent` (local player): moves `GuardRight` and `GuardLeft` under `ItemSway`; `GuardRightIK` and `GuardLeftIK` (`HandIKModifier`, after the held item's one) bend both arms to them. The poses and the parry path are exported on `block_view_component.tscn`. With a tool both hands hold the handle, high on the left with the head pointing down to the right. The parry is the right hand's path from the `parry` clip, sampled at 13 points and moved in front of the camera, so the owner sees the sweep that others see; the left hand lets go and drops. If the clip changes, sample it again.
- `BlockSoundComponent` (every peer): raise, parry, break, and `ToolData.block_sound` for a blocked hit.

### Swimming and drowning

Every peer works out who swims from the synced position, so there is no new synced property. Only drowning sends something: one small RPC per second from the swimmer.

- `WaterComponent` (under `Terrain`, every peer): `get_depth()` and `get_current()`. Players and items find it with `WaterComponent.find_for(self)`, a group lookup, because they are not part of the level. It is null in a level without water.
- `SwimComponent` (Player). Every peer: sets `Player.is_swimming` once the feet are `float_depth` (2.1 m) under water, or `lying_depth` (0.3 m) for a knocked or dead body. Runs before the other physics components (`process_physics_priority` -1). Owner: `get_velocity()` gives `MovementComponent` and `CrawlComponent` the velocity in the water (buoyancy, drag, current), and `tire()` spends the stamina (`swim_time`, `sprint_cost_factor`).
- `MovementComponent` doesn't emit `landed` in deep water, so falling into it is free.
- `UnderwaterFilter` (`src/ui/`, first under `HudRoot`): tints the screen blue while the active camera is below the surface. It multiplies the picture, so it stays dark at night. Its `color` sets the look. `UnderwaterSoundComponent` checks the same thing for the sound.
- `DrownComponent`: the owner asks for a hit every `interval` (1 s) while its stamina is 0. The server checks that the player swims and limits the rate. The last hit goes through `DeathComponent.kill()`, which skips the knock.
- `SwimPoseComponent` (every peer): blends `Swim` over the locomotion and carry animations, and `SwimMove` (treading to swimming) from the synced Run and Walk amounts. The owner's own model moves back while swimming, so the head stays out of the first-person camera.
- `CarriedFollowComponent` tows the carried body next to a swimming carrier (`swim_offset`). `ReviveComponent` refuses while the helper swims.

### Death and respawn

`HealthComponent.died` (server) starts it. `DeathComponent` tells every peer with one reliable RPC and sets `Player.is_dead`, which the input components check (movement, camera, tools, interaction, loot, inventory). The local player also emits `Events.local_player_died` and `local_player_respawned`, which the HUD follows.

- `DeathComponent` (every peer, server decides): `died(drops_items)` and `respawned`. Late joiners ask with `request_state()`. So does an owner whose health is 0 without a death and without a knock, in case the relay lost the packet. In multiplayer it asks `KnockComponent.try_knock()` first and only dies on `KnockComponent.bled_out`.
- `DeathPoseComponent` (every peer): turns the AnimationTree off and plays `death/Death` on the AnimationPlayer. A knocked body blends from lying or crawling into `limp/limp` instead: the end of the death clip, moved to where the knocked body lies (`src/resources/animation_definitions/player_limp.tres`, made once from `death.glb`). A body has no collision layer, so it doesn't block players or their aim.
- `DeathCameraComponent` (owning peer): its own camera pulls out of the current view (the eyes, or the knocked camera) and circles the body; a ray keeps it out of trees and rocks.
- `DeathDropComponent` (server): takes everything out at once, the cursor's stack too, then spawns one stack every 0.1 s. A full inventory of 36 stacks stays far below the relay's 16 KiB per 250 ms.
- `DeathScreen` (`src/ui/`): the menu, 3 s after dying. The button calls `RespawnComponent.request_respawn()`, the server checks that the player is dead, and the owner moves itself to the level spawn.
- A solid body that teleports sweeps the items and players it touches along at a huge speed (items flew up to 1.6 km). So `DeathPoseComponent` makes the body solid again only 2 physics steps after it moved; other peers wait up to 1 s for its new position. Keep to this in anything else that teleports a player.
- `MovementComponent` stops moving a dead body once it is on the ground. Otherwise the items that drop inside it carry it away.

### Knocked state, revive and carry

Multiplayer only, server-authoritative. Only events are sent: one reliable RPC per change, nothing per frame. In singleplayer `try_knock()` says no and the player dies.

- `KnockComponent` (victim): `state` is `UP`, `DOWN` or `GETTING_UP`; `Player.is_knocked` is true unless `UP` and stays true through a death that follows, until the respawn. `bleed` starts at `max_bleed` (100) and drains over `bleed_time` (60 s) on every peer by itself; the server sends the state, bleed, pause and carrier together on every event, so the next one fixes a lost packet. Damage at 0 health arrives as `HealthComponent.hit_at_zero` and comes off the bleed. `revive()` restores `revive_health` (20) and plays the stand-up for `get_up_time` (4.1 s) before control comes back. `set_carrier()` picks up or puts down; a put-down lands `put_down_distance` (1.6 m) in front of the carrier, short of walls, and the owner moves itself there. Signals: `state_changed`, `bleed_changed`, `carrier_changed`, and `bled_out` on the server. Late joiners ask with `request_state()`. The local player emits `Events.local_player_knocked` and, once standing, `local_player_revived`.
- `KnockControlsComponent` (owner): hold interact for `give_up_time` (3 s) to give up, jump to break free while carried. Asks the server through `KnockComponent`.
- `KnockCameraComponent` (owner): the `Orbit` camera, third person around the body; the mouse turns it. `CameraComponent` ignores the mouse meanwhile. Back to the eyes once `UP`.
- `CrawlComponent` (owner, physics step): moves at `crawl_speed` (1 m/s) where the orbit camera looks; `MovementComponent` rests while knocked. The crawl clip has its head towards -Z, so the body's +Z points back. Still while revived, carried or getting up.
- `KnockPoseComponent` (every peer): turns the AnimationTree off and plays fall, lying, crawl (when the body moves faster than `moving_threshold`, measured over 0.2 s), being carried and stand-up on the AnimationPlayer.
- `KnockShapeComponent` (every peer): the capsule is `knocked_height` (1.2 m) while knocked, so the body crawls under things; no collision while carried. Each player gets its own copy of the capsule.
- `KnockHitboxComponent` (every peer): turns on `KnockHitbox`, a StaticBody3D child of the player with a capsule lying along the body (3.4 m long, 0.8 m radius), while the player is down and not carried. It is on physics layer 2 ("Player") with no mask, so it never blocks movement; only `InteractionRaycast` (mask 1 and 2) sees it. Revive, carry and melee turn what the ray hit into its player with `KnockHitboxComponent.get_player()`. Any new ray that should find knocked players needs layer 2 in its mask.
- `CarriedFollowComponent` (every peer, `process_priority` 10): puts the carried body at `offset` and `turn` from the carrier's drawn model every frame, then snaps its own `VisualSmoothingComponent` (`snap()`), so it never lags. On the carrier's own peer the body moves to render layer 20, which the carrier's first-person camera leaves out.
- `ReviveComponent` (helper): the owner holds interact on a down, uncarried, unpaused player; letting go, moving, looking away or a server refusal stops it. The server checks every frame (`server_reach` 6 m, both still able), pauses the victim's bleed, and calls `revive()` after `revive_time` (10 s). One reviver per victim. Sets `Player.is_reviving` on every peer.
- `RevivePoseComponent` (every peer): kneel, kneeling idle, get-up at 2x on the AnimationPlayer; the owner's `CameraRoot` drops 0.8 m while kneeling.
- `CarryComponent` (helper): the `carry` action (right click) picks up the looked-at knocked player or puts the carried one down. The server checks the distance and both players, and drops the victim when either side changes (death, knock, revive, break free, disconnect). Sets `Player.is_carrying`; late joiners ask with `request_state()`.
- `CarryPoseComponent` (every peer): blends `Carry` (carry idle, walk and run, using the synced Walk and Run amounts) over the normal locomotion in the AnimationTree. Nothing extra is synced.
- `Player.has_free_hands()` is false while dead, knocked, carrying, reviving or on a raft. Looting and pickups check it. `Player.can_use_tools()` is false while swimming instead of on a raft; tools, the held item and the hand IK check that one.
- `LookModifier.animation_tree`: the head look rests while the tree is off (knocked, kneeling, dead), so the pose components don't have to save and restore it.
- `KnockedHud` (`src/ui/`): the bleed bar (`BleedBar` type variation) in the health bar's place, and the prompts.

### Mixamo animations

Mixamo clips are downloaded as FBX Binary, Without Skin, 30 fps, no keyframe reduction, In Place, all from the same Mixamo character, into `assets/animations/entities/player/`. Each one is imported as an Animation Library with `common/importers/mixamo_import.gd` as its import script (trimming and Remove Immutable Tracks off).

- The script reads `src/resources/animation_definitions/player_retarget.tres`: the player's skeleton (names, parents and rest pose, copied from `player.tscn`), which Mixamo bone drives which bone, and the clips to cut from each file (frames, loop mode, turn, centering).
- Both rigs are in a T-pose at rest, so each Mixamo bone's turn away from rest is given to the matching bone, after lining up bones that point slightly differently at rest. Only the root (`HipsCtrl`) moves; the hips height is scaled to the player's legs (about 1.56x).
- Centering slides the hips so a body lying down ends up above the player's position (fall, lying) or starts there (stand-up).
- Zombies use the player's model and skeleton (the Kenney skins share one texture layout), so their clips (`assets/animations/entities/zombies/`) go through the same profile, named after the file without `zombie_` (`attack_1`, `burrow_up`, ...). The attacks are cut short after their last hit, the deaths are centred to their end like the fall, and `burrow_up` starts at the zombie's feet.
- A new clip: add a `RetargetClip` to the profile, set the file's import like the others, and add the library to the AnimationPlayer of the Player or the Zombie. If the player's skeleton changes, copy the rest pose again.
- `RetargetClip.height` moves a clip up or down, which puts the waterline of the swimming clips at `SwimComponent.float_depth`. `Centering.IN_PLACE` takes the forward movement out of a loop that was not downloaded In Place (`swimming.fbx`).
- `RetargetClip.upper_body` is for clips that only play over the upper body (`tool_block`, `unarmed_block`, `parry`). The hips stay at rest and the spine takes over their turn; otherwise the guard points 45 degrees to the side.
- After changing `RetargetClip`, the profile or the import script, restart the editor before it imports. An open editor still runs the old script, and Godot keeps the bad result as up to date. A library of about 170 bytes in `.godot/imported/` is empty ("Animation not found"): select the `.fbx` and reimport it.
- `laying.fbx` is unused (a frozen pose 1 m above the ground; the lying pose is the fall's last frame).

## Items and inventory

- `ItemData` (`Resource`): `item_name`, `stack_size` (default 64), `item_type` (`RESOURCE`, `WEAPON`, `BUILD`, `CONSUMABLE`, `TOOL`), `icon`, `world_scene_path`, and an optional `tool_data`. An item cannot be dropped unless `world_scene_path` is set. Item resources sit next to `item_data.gd` in `src/resources/item_definitions/`; `log.tres` is the example.
- `InventorySlot` (`RefCounted`): `item_data`, `quantity`, `durability`, `is_empty()`, `is_same()`, `clear()`, `copy_from()`, `take_from()`, `swap_with()`. Also holds the cursor's stack.
- `InventoryComponent`: 9 hotbar plus 27 main slots (both exported) and `held_slot`, the cursor's stack (index `CURSOR`). Only data and rules: `add_item()` (fills partial stacks first, then empty slots, hotbar before main, and returns the leftover), `get_available_space_for()`, `has_items()`, `take_items()`, `remove_at()`, `take_all()`, `wear_item()`, and the cursor moves `click_left()`, `click_right()`, `place_one()`, `gather()` and `put_cursor_back()`. The server has the real one of every player, the owner a copy, other clients none (`has_slots()`).
- `starting_items` (exported on `InventoryComponent`, set on the Player): the server gives them to every player that spawns. The starter axe and pickaxe are there until the helicopter loot exists.
- Durability belongs to the slot, not the resource. It travels with every move, drop, spawn (`InteractionComponent.durability`) and pickup, so a worn tool stays worn. `-1` means a new item. `wear_item()` lowers it and removes the item at 0.
- Items never change on a client alone, see Inventory authority.

World item (`Log`, `RigidBody3D`): `InteractionComponent`, `FallRecoveryComponent`, `SettleComponent`, `FloatComponent`, `ImpactSoundComponent`, `CollisionShape3D`, `MeshInstance3D`. No `MultiplayerSynchronizer`.

### Inventory authority

The server owns every inventory. The owner sees its own actions at once, and the server's answer corrects them silently if it disagrees.

- `InventorySyncComponent` (Player): components `register()` an action on every peer in `_ready()`: a name, the argument types, `predict` and `perform`. The owner calls `request(name, arguments)`.
  - `predict` (owning client) changes only the inventory, the way success would. It runs again after every answer, so it plays no sounds and emits nothing.
  - `perform` (server and singleplayer) checks everything, then changes the inventory and the world. If it returns false it must not have changed anything; the owner's prediction then undoes itself. The server refuses unknown actions and wrong argument types before that.
  - Registered now: `left`, `right`, `one`, `gather`, `select`, `drop`, `back` (`InventoryActionsComponent`), `pickup` (`InteractionController`) and `forage` (`ForageComponent`), which are not predicted, because another player may be faster, `eat`, `build` and `campfire`. Chests, trading and crafting should register theirs the same way.
- Any other server code just changes the player's `InventoryComponent` (`add_item()`, `wear_item()`, `take_all()`). The sync notices and sends it.
- Actions are numbered and done in order, once each. The server answers at most every 0.05 s with the number of the last action it did and the slots that changed (13 bytes a slot). The owner starts over from the server's slots and repeats the actions that are still on their way.
- Lost packets (the relay can drop reliable ones): the server notices a gap in the actions and asks for them again; the owner sends unanswered ones again after 1.5 s, then after 3 and 6. A gap in the answers makes the owner ask for the whole inventory, and after its last answer the server repeats the number three times, unreliably. At rest nothing is sent.
- `InventoryActionsComponent`: moving, dropping and the hotbar choice. The server knows `selected_hotbar_index`, so `ToolComponent.get_tool()` looks into the real inventory there instead of trusting `held_item_path`. A drop further than 8 m from the player appears at the player, and a player gets 20 drops per second (30 at once after lag).
- `InventoryControlsComponent` (local player): hotbar keys, wheel and the `drop` key. Holding it drops 10 a second after 0.5 s (`hold_delay`, `drop_interval`), from the cursor, else the hovered slot (`hovered_slot`, set by `InventoryUI`), else the hand. It stops with the stack or when the source changes.
- Holding the drop key for 6 s cost the client 6 KiB/s with everything else, 2 KiB in the worst 250 ms window (16 allowed).
- When a player leaves, its inventory is gone. Keeping it for a rejoin belongs to world persistence (todo 135); `get_stacks()` and `set_stacks()` read and write a whole inventory.

### Raw resources

One `ItemData` in `src/resources/item_definitions/` and one world scene with the same name in `src/gameplay/interactables/`. Data and scenes only, no code of their own. All stack to 64, except the potions (16 and 8).

| Item | File | Model | Type | Comes from |
| ---- | ---- | ----- | ---- | ---------- |
| Log | `log` | `tree-log-small` | `RESOURCE` | trees |
| Stone | `stone` | `resource-stone` | `RESOURCE` | rocks |
| Planks | `planks` | `resource-planks` | `RESOURCE` | barrels and boxes, later processed from logs (todo 35) |
| Scrap Metal | `scrap_metal` | `metal-panel-narrow` | `RESOURCE` | barrels and boxes |
| Raw Fish, Large Raw Fish | `raw_fish`, `raw_fish_large` | `fish`, `fish-large` | `CONSUMABLE` | fishing (todo 40) |
| Zombie Meat | `zombie_meat` | `meat-raw` | `CONSUMABLE` | zombies |
| Cooked Meat | `cooked_meat` | `meat-cooked` | `CONSUMABLE` | zombie meat over a campfire |
| Paddle | `paddle` | `Raft_Paddle` | `TOOL`, stack 1, no `ToolData` | only `/give`, later the bench (todo 35) |
| Crystal (the currency) | `crystal` | `crystal_model.tscn` (`crystal.fbx`) | `RESOURCE` | zombies, barrels and boxes |
| Small Health Potion, Large Health Potion | `health_potion_small`, `health_potion_large` | `bottle`, `bottle-large` | `CONSUMABLE` | barrels and boxes (large: barrels only) |

- The world scenes use the `.glb` as a child node (`Model`) instead of an embedded mesh, with the body's origin in the middle of the model and a box shape at least 0.12 m thick. Copy `stone.tscn` for a new item.
- Food has an `ItemData.food_data` (`FoodData`), see Hunger and eating.
- The crystal has no code of its own: it is an item like the others, so the server owns it and dropping, giving, merging and dying already work. `crystal_model.tscn` puts the glowing `crystal_material.tres` (emission only, no light) on the model, for the world and for the hand.
- `TestResources` in `map.tscn` holds a stack of 64 of each near the spawn, except logs, stone and scrap metal, for testing. Delete the node to remove them (todo 75).
- Items placed in a level simulate on every peer until they rest, like dropped ones.

### World item sync

- `ItemSync` (`Systems`, `item_sync.gd`): every peer simulates an item's fall by itself, with its own impact sounds and splashes. The server sends events only: spawn, place (at rest), rest, quantity, remove, merge. 5 to 40 bytes each.
- Events go into one queue per peer and are sent as one reliable batch every 0.1 s, at most 1000 bytes, so items can never use more than about 10 KiB/s per peer. The rest waits its turn.
- Batches are numbered. A client that misses one, or hears from the unreliable check every 2 s that it did, asks for the whole state again.
- When an item settles, the server sends where; the client's copy glides there. An item a client woke that settles without news goes back to its last known place.
- Ids: dropped items count up from 1 (`Item_N`), level items start at 2^30 in tree order.
- `push_item()` (server): wakes an item and sends it as a SPAWN with its new speed, so every peer simulates the push and the server's REST corrects it. A client forgets the item's old resting place then.
- `ItemMerger` (server): every 0.25 s it looks for `min_stacks` (3) stacks of one kind within `radius` (2 m), at least two of them with room left, and calls `ItemSync.merge_items()` for those. Full stacks only count towards the three. Emptied items glide into the target and count as gone at once; `StackLabelComponent.hold()` changes the number when they arrive.
- Two players dropping 64 stones each in 3 s: 1.5 KiB in the worst 250 ms window, of 16 KiB allowed. It was 16 KiB with drops before.

### World item physics

- Dropped items used to disappear in singleplayer for two reasons (tested with 600 simulated drops on the map terrain under Jolt): about 7% tunneled through the terrain trimesh while falling, half rolled 8 m or more downhill, and about a quarter ended up in the sea. The log is a thin cylinder, so it rolls.
- Every world item `RigidBody3D` sets `continuous_cd = true` (stops tunneling) and `angular_damp = 8.0` (stops long rolls; median travel went from 8 m to under 4 m).
- `FallRecoveryComponent` is a safety net for gaps in the collision. It has an exported `parent` (`RigidBody3D`) and `min_y` (default -50, below the sea floor). If the parent falls below `min_y`, it is put back where it started, with no velocity. Runs on every peer.
- New world item scenes should use the same body settings and add a `FallRecoveryComponent`, a `SettleComponent`, an `ImpactSoundComponent`, a `FloatComponent`, and for stackable items a `StackLabelComponent`.
- `SettleComponent` (every peer) freezes an item once it has come to rest. Items in a pile shake by a few millimetres and keep each other awake, so they were synced forever (about 15 KiB/s for 36 items). An item that leaves wakes the ones within 2 m, so they fall.
- `StackLabelComponent` shows the stack size above the item when it is more than 1. It follows `InteractionComponent.quantity_changed`, so it also updates when the synced quantity arrives.
- `ItemPusherComponent` (Player and Zombie, server): every 0.1 s, items within 1 m of the feet of a body that moves faster than 1 m/s get pushed forward and away (`ItemSync.push_item()`), at most every 0.4 s each. It works from the synced position, so clients' players push too. Items are on layer 1 like the players, so a client's player can bump into an item for the moment before the push arrives.
- Items in the sea float (design decision). `FloatComponent` (every peer) lifts the body to the surface by setting its velocity, without forces, so it comes to rest there and `SettleComponent` freezes it. The current does not move items, because they would be synced forever.

### Held item

- `HeldItemComponent` shows the model of the selected hotbar item. Every peer sees it at `HandAnchor`, a `BoneAttachment3D` on `RightHand` under `Root/Skeleton3D`.
- In first person, `HandIKModifier` (`SkeletonModifier3D` under `Root/Skeleton3D`) bends the local player's right arm so the hand follows `ViewAnchor` under the camera, also when looking up or down. It is only active for the local player while an item is shown. The hand's turn around the forearm is shared with the arm (`upper_arm_twist` 0.4, `forearm_twist` 0.8), because a wrist that turns alone pinches the mesh. The share fades out towards half a turn, so the arm never flips over. This also applies to the guard's two modifiers. Swinging moves `ViewAnchor`, so hand and item move together. The axe chop is the hand path of the third-person `Attack` animation, sampled every 0.05 of its length into `_CHOP_OFFSETS` and `_CHOP_TURNS` (camera-space offsets and rotation vectors, scaled down to fit the view), so the owner sees the same swing other players see. If the attack animation changes, sample it again. A punch fades `HandIKModifier.influence` to 0 and back, so the arm leaves the view and plays the same `Punch` animation as with empty hands, with the item in it. The rest grip is the `ViewAnchor` transform in `player.tscn` (rotation Y 76 degrees, tuned by eye in the editor); the chop is relative to it, so the grip can be adjusted in the editor without touching the code. Known: the local arm stretches to reach the wind-up pose (only the owner sees it). `ViewAnchor` uses the hand bone's axes.
- The owning peer sets `held_item_path` (the `ItemData` resource path, empty for bare hands) and the `MultiplayerSynchronizer` replicates it (on spawn and on change). Visual only; the host does not validate it.
- `ItemData.held_scene` is a visual-only scene (no physics, scripts or synchronizer). `held_position`, `held_rotation` and `held_scale` place it in the hand, the same for every player. `view_scale` shrinks it around the fist in first person only (the axe uses 0.85). Hand bone axes: +Y to the fingers, -X to the thumb, -Z out of the palm; the middle of the fist is about `(0, 0.16, -0.06)`. A tool handle runs along -X with the blade towards +Y. `log.tres` uses `tree-log-small.glb` directly.

### Tools

- `ToolData` (`Resource`, in `ItemData.tool_data`): `tool_type` (`HAND`, `AXE`, `PICKAXE`, `HAMMER`), `tier`, `use_cooldown`, `damage` (health a hit takes), `max_durability` (0 never breaks). `starter_axe.tres` swings every 0.6 s and has 50 durability. `unarmed.tres` is the punch (0.5 s), used for empty hands and non-tool items. Tools have a `stack_size` of 1.
- `ToolComponent` turns a held `attack` input into swings. One path for singleplayer, host and clients:
  - Owning peer: swings only while the mouse is captured and the inventory is closed. Plays its own swing at once, then sends `_request_use` to the host.
  - Server: checks that the sender owns the player and limits the swing rate (one swing may come early, because lag can bunch requests), plays the swing, emits `tool_used(tool)` and sends one unreliable `_show_use` to every other peer. Nothing is synced per frame.
  - The tool comes from the replicated `held_item_path`. After switching items there is a 0.2 s `equip_delay`, so the host knows the new item before its first swing.
- To make a swing do something, connect to `tool_used` on the server. On a hit, call `wear_tool()`, which wears the tool that swung, in the server's inventory. `swing_started` is for the owning peer only and fires when its swing begins.
- The local player doesn't play the body attack animation with a tool, because it bends the head into the camera; `HeldItemComponent.play_swing()` swings the hand through `ViewAnchor` instead. Punching shows the own arm.
- New tool: an `ItemData` resource with `tool_data`, and a world scene copied from `starter_pickaxe.tscn` (the `.glb` as a child node, like the raw resources). `starter_pickaxe.tres` uses the same grip values and swing as the axe.

### Harvesting (trees)

Trees only exist near each peer's own camera, so everything goes by id. An id is `Vector3i(chunk x, chunk y, index in chunk)` and means the same tree on every peer, because every peer generates the same trees. `Terrain.get_tree_transform(id)` works without the tree being built, so the host can check trees far from its own camera.

1. Owning peer: `ToolComponent.swing_started` starts a timer in `HarvestComponent`. When the swing lands (0.45 of the cooldown) it checks the `InteractionRaycast` (`reach` 3.5 m), shows the hit at once and sends `_request_hit(id, point)` to the host.
2. Server: accepts one hit per accepted swing (`tool_used`), only from the player's owner, and only within `reach + reach_slack` of the player. It adds the damage in `HarvestRegistryComponent`, wears the tool, and tells the other peers with an unreliable `_show_hit`.
3. When the tree breaks, the server sends a reliable `_show_harvested(id, angle)`. Every peer marks the id, `Terrain.remove_tree()` puts a stump there, and `HarvestEffectsComponent` topples the tree. After `fall_time` the server spawns the logs along the trunk.

- `HarvestRegistryComponent` (under `Terrain` in the map): server-side damage, and the list of cut trees on every peer. It belongs to the level, so it resets on a level change. Late joiners call `request_state()` and get the ids packed in 4 bytes each. If the relay dropped `_show_harvested`, the client's next hit on that tree makes the host send it again.
- `HarvestableComponent` (under a tree's `StaticBody3D`) only holds the id. `HarvestEffectsComponent` (under the tree) shakes, throws chips and falls; visual only.
- `HarvestData` (`tree.tres`): best tool, hits (4 to 7 by size), `wrong_tool_factor` (3, also used for punching) and drops (2 to 4 logs).
- Nothing is synced per frame. Cost per hit is one small RPC to each peer; a fallen tree adds up to 4 synced logs.
- `EntitySpawner.spawn_dropped_item()` now also works in singleplayer, so everything that drops items uses it.
- Changing `trees_per_hectare`, `tree_seed`, the island shape or the placement rules changes which tree an id means, so all players need the same build.

### Mining (rocks)

Rocks use the same path as trees (swing, hit request, `HarvestRegistryComponent`). What differs:

- `RockFieldComponent` (under `Terrain`, editor and every peer) places all rocks once from `rock_seed`, about 30 ms, and streams the near ones through `Terrain.stream_chunks()`. Nothing is synced. `rock_count` is the real number on the island, while trees are counted per hectare of forest. Nothing is placed on ground too steep to walk on (`MIN_FLATNESS`).
- Each cluster belongs to a zone: steep (`steep_share`, steeper than `tree_min_flatness`), high ground (`high_share`, above `high_ground`), or anywhere trees can grow. Rocks keep clear of tree trunks, each other and the player spawn, and lie along the slope.
- A rock id is `Vector3i(cluster, 0, 512 + rock in cluster)`. Tree ids stay below 512 in z, so one registry holds both; `RockFieldComponent.is_rock_id()` tells them apart.
- The first clusters go to the isolated islands (`clusters_per_island`).
- `rock.tres` sets `needs_best_tool`: other tools do no damage and don't wear. The reticle then shows `needs_tool_text` without an input icon (`blocked`).
- The server sends the total damage with every hit (unreliable, `_receive_damage`), and `DamageShrinkComponent` shrinks the rock and its collision to match. A lost packet is fixed by the next hit. A late joiner sees a half-mined rock at full size until its next hit; broken rocks are in the same list as cut trees.
- `HarvestEffectsComponent.play_break()` bursts the rock. The server spawns the stone in a ring where it was.
- Changing the rock settings, the terrain or the tree settings changes where rocks are, so all players need the same build.

### Loot containers (boxes, barrels and rare chests)

Built like the rocks: placed from a seed on every peer, streamed near the camera, and only events are sent. A container id is a plain number.

- `LootData` (`cardboard_box.tres`, `barrel.tres`): scenes, count on the island, hold time, number of items a weighted list of `LootEntry`, and `bonus_drops`. A new kind of container is a new `LootData` in `LootFieldComponent.containers`, plus a scene copied from `barrel.tscn`.
- `BonusDrop` (`bonus_drop.gd`): an item, a chance and an amount that come on top of the normal loot. `LootData` and `EnemyData` both have a list of them (`bonus_drops`), rolled by the server. Crystals and potions use it.
- `LootFieldComponent` (under `Terrain`, editor and every peer) places everything in about 8 ms. Groups are camps of 3 to 5 on flat land, or 1 to 2 on the beach (`beach_share`). They keep clear of each other, the player spawn, and rocks and tree trunks (`RockFieldComponent.is_clear()`).
- Isolated islands: the first groups go there (`groups_per_island`), as a part of the counts. Rare chests (`chest`, `rare_chest.tres`) are placed before everything else, one on each of these islands and two on the larger ones (`two_chests_reach`), with ids from `CHEST_ID_START` (1000). `get_chest_ids()` lists them.
- `LootData.pile_size`: this many of the same item come out as one stack, so a chest with 15 crystals is 4 synced items and not 15.
- `LootComponent` (Player). Owning peer: runs the hold and has `target` and `progress` for the reticle. The key has to be pressed on the container itself. When the hold is done it sends `_request_open(id)`. Server: checks the owner, the distance (`server_reach`) and the time since this player's last container (half the hold time, because lag can bunch requests). The hold itself is not verified.
- `LootRegistryComponent` (under `Terrain`): the open containers on every peer. The server opens each one once, sends one reliable `_show_open(id)`, rolls the items and spawns them with `EntitySpawner`, so the first of two players gets it open and the loot is for anyone. If a client missed the message, its next try makes the host send it again. Late joiners call `request_state()`.
- `LootableComponent` (under the container's `StaticBody3D`) holds the id and data, swaps the closed and open model and plays the sound.
- Cost: one small RPC per peer for each container, plus 1 to 10 synced items.
- Changing the loot, rock, tree or terrain settings changes where containers are, so all players need the same build.

### Wild plants (picking)

Built like the loot containers: placed from the world seed on every peer, streamed near the camera, only events are sent. All numbers of a kind are in its `ForageData`.

- `ForageData` (`src/resources/forage_definitions/`): count on the island, habitat (anywhere, forest, meadow, beach), patches, the item and amount, seed item and chance, `regrow_days` (0 is never), `slow_radius` and `slow_factor`, `grass_gap`. A new kind is a new `ForageData` at the **end** of `ForageFieldComponent.plants` plus a scene copied from `berry_bush.tscn`.
- `ForageData.patches_per_island`: that many patches of the count grow on each isolated island (3 berry bushes, 1 patch of mushrooms).
- A plant id is a number: the kind times 1000 plus its index, so changing one kind keeps the ids of the others. All kinds together take about 40 ms to place.
- `ForageFieldComponent` (under `Terrain`, editor and every peer) places and streams them, clear of rocks, trunks and containers. It also answers `get_speed_factor()` for the bushes and `has_grass_at()`, which it gives to `Terrain.grass_filter`, so the tall grass doesn't hide small plants.
- `ForageRegistryComponent` (under `Terrain`): when each picked plant is ripe again, on the `DayNightComponent` clock. The server decides and sends one reliable `_show_picked(id, ripe_at)`; growing back needs no message, because every peer has the clock. Moving the clock (`/time`, sleeping later) moves the plants along. Late joiners call `request_state()`.
- `ForageableComponent` (under the plant's `PickBody`) swaps the ripe and picked model. Without a picked model the plant is gone. `PickBody` is on physics layer 4 (Interactable) only, so nothing collides with it and swings go through.
- `ForageComponent` (Player). Owning peer: looks for a plant along the `InteractionRaycast`, up to what that ray hits. `InteractionController` shows the prompt and calls `pick()`. Server: checks hands, distance and ripeness, puts the item (and maybe a seed) into the inventory and drops what doesn't fit.
- `UndergrowthComponent` (player and zombie) tells `MovementComponent` and `WalkerComponent` how much a bush slows, on the peer that moves the body. It is only a lookup, no areas. Both need it set as their `undergrowth` in the scene.
- Seeds and the bamboo shoot use the first growth stage of the plant as their model. The icons (128 px) are renders of the models.
- Plant models: scenes in `assets/models/world/foliage/` that inherit the `.fbx` and give it the `plant_*_material.tres`. They all use `plant_sway.gdshader`: one flat color and the same wind as the trees. `plant_leaves_material.tres` has the leaf color of the trees (berry bush and apple tree). How much a plant bends is set on its mesh (`sway_strength`, `plant_height`, instance uniforms); bamboo, wheat and apple trees sway, bushes stand still. Items use the plain `.fbx`.
- Cost: one small RPC per peer for each picked plant.
- Changing a `ForageData`, or the loot, rock, tree or terrain settings, changes where plants are, so all players need the same build.

### Status effects

- `StatusEffectData` (`src/resources/effect_definitions/`): kind (`HEALING`, `POISON`, `SPEED`, `STAMINA`, `LUCK`), message, color, strength, duration. The `mushroom_*.tres` are the weak raw ones; potions (todo 173) get stronger files of their own.
- `StatusEffectComponent` (Player). Server: `add()` starts one (a new one replaces its kind), healing goes through `HealOverTimeComponent`, poison takes health every second as `DamageKind.POISON` and can knock or kill. All of them end at 0 health. The owning client gets one RPC when one starts and counts down by itself; other peers don't know them.
- Who asks for them with `get_strength()`: `MovementComponent` (speed on land, stamina cost of sprinting; owner), `LootComponent` and `ForageComponent` (luck; server). `LootData.roll_items(luck)` moves the weights closer together and raises the bonus chances. Zombie drops have no luck.
- Mushrooms: there is one `mystery_mushroom.tres` ("??? Mushroom"). Its effect is only rolled when it is eaten, so all of them stack and nobody, cheaters included, can know it. Identifying and brewing (todo 178, 173) should roll it the same way, from `FoodData.random_effects`.
- `EffectList` (`src/ui/`, under `HudRoot`): one line per effect with the time left, above the health bar.

## Interaction

- `InteractionController` (in `Components`) uses the `InteractionRaycast` under `CameraRoot/Camera3D`, which reaches 4 m forward from the camera. Only the local player runs it. Each frame it resets the reticle to default, then checks what the ray hits (nothing is checked while the inventory is open). If the target has an `InteractionComponent`, the reticle changes, and on `interact` the controller calls the component and runs the pickup flow.
- Reticle: `change_reticle(name, prompt_text, progress, right_click_text)` with `default`, `grab` (item), `chop` (right tool) `punch` (anything else that can be hit) and `blocked` (text only, for something the tool in hand does nothing to). Under it a prompt shows the input icon and what it does, for example the item's name. The icons are fixed to keyboard and mouse until keybinding or controllers exist. When the ray does not hit an item, the controller looks at `LootComponent.target` and then `HarvestComponent.get_target()`. `change_reticle()` also takes a progress (0 to 1), which `ProgressRing` draws around the reticle for inputs that are held. `right_click_text` is a second prompt beside the first, always with the right click icon: "Carry", "Put down" and "Hold to block, tap to parry". Never write "right click" into a text, use this.
- The block prompt comes last: it shows when `MeleeComponent.is_facing_fighter()` (something with a `HealthComponent` within the swing's reach that isn't knocked or dead) and nothing else has a prompt. It also shows while friendly fire is off, because clients don't know that rule.
- `InteractionComponent` (on interactables): exports `parent`, `interaction_type` (only `ITEM` so far), `item_data`, `quantity`; emits `item_collected(parent)`.

Pickup: the controller checks `get_available_space_for()` and requests the `pickup` action (see Inventory authority). The server checks for free hands, that the item is within `server_reach` (8 m) and that it is still there, then `add_item()` puts in what fits. If nothing is left, `remove_world_item()` removes the item, otherwise its quantity becomes the leftover.

Removal: all world-item removal goes through `EntitySpawner.remove_world_item()`, which tells `ItemSync`.

## Building and campfires

Only events are sent. A campfire costs nothing while it burns.

- `BuildData` (`campfire.tres`): costs (`ItemCost`), refund share, scene path, ghost model, clearance and steepest ground. `campfire_stand.tres` has no scene, because the stand is added to a campfire.
- `BuildComponent` (Player): the `build` key (B) shows a ghost of the first entry in `builds` there are materials for. Pressed again it goes to the next one, and closes after the last. An entry without materials shows what it needs instead. Builds with `BuildData.floats` go on the water (see Raft). `Player.is_placing` (local only) keeps the mouse buttons from swinging, blocking and eating, until they are released after the click. The owner requests the `build` action with the number in `builds`, the spot and the yaw. The server checks the distance and the spot again, takes the materials and spawns it. Trees and rocks only exist near the server's own camera, so for those it relies on the owner. The building system (todo 37) should grow out of this component.
- `EntitySpawner.spawn_structure()` puts a `Structure` (root script: its `BuildData` and the injected spawner) into `EntityRoot` through the `MultiplayerSpawner`, so late joiners get it too. `scatter_item()` throws items out of a place.
- `campfire.tscn` is a `Structure` with:
  - `FuelComponent`: every peer counts down by itself. A change sends the whole time left. 2 min at the start and per log, 10 min at most.
  - `CampfireStandComponent`: the stand's model and collision, once it is built.
  - `CookingComponent`: six slots. The server times the cooking, only while the fire burns, and sends all slots with every change. Cooked means `food_data.cooked_item` is empty. `CookingViewComponent` hangs the models between `FirstHook` and `LastHook`.
  - `FireViewComponent` (flames, light, the `fire_crackle` loop while it burns, `campfire_start` when a log lights a dead fire) and `LureComponent` (server: every 5 s at night `SensesComponent.lure()` gives wandering zombies within 40 m a spot near the fire to walk to; it shows them no player).
  - `HealthComponent` (60, `is_creature` off) and `StructureBreakComponent`: tools and fists break it. On `died` each component drops what it holds: half the cost, and the food.
- `CampfireUseComponent` (Player): picks what `interact` does from the item in hand. Raw food hangs, a log adds fuel (tap) or builds the stand (hold), anything else takes food off, cooked first. It is the `campfire` action: the server checks the items and does it.
- `meat-cooked.glb` gets `meat_cooked_material.tres` in its import settings, because its UVs belong to `Textures/meat.png` and the file names `colormap.png`.

### Raft

`raft.tscn` is a `Structure` too, with `HealthComponent` (120), `StructureBreakComponent`, four `Marker3D` spots and:

- `RaftSeatsComponent`: who sits where, as player node names. The server gives the closest free spot and frees the spots of knocked, dead and gone players. Every change sends all four names (reliable), late joiners ask. It calls `sit()` and `get_off()` on the riders' `RideComponent` on every peer, and tries again for a rider that isn't in the world there yet.
- `RaftMovementComponent`: only the server simulates. `get_push()` adds up the riders; speed and turning grow with the square root of it. The hull is nine points (`BuildData.get_hull_points()`) checked against `WaterComponent.get_water_depth()`, which uses the height map, so it works where the ground isn't solid. A box query finds trees, rocks and other rafts; trees and rocks only exist near players. It never moves into shallower water than it is in, so it can always get away. The height is fixed.
- Clients move the raft on with the last speed (0.4 s at most) and ease to the server's position. The one who steers sees the raft react after a round trip through the relay.

`RideComponent` (Player):

- Owner: `interact` boards (the raft looked at) and leaves (`InteractionController` calls it). The keys are sent when they change and every 1 s while held; the server forgets them after 3 s, so a lost packet can't keep one pressed.
- The server takes the paddle from the real inventory (the selected slot), bare hands count for 0.3.
- Every peer, every frame: puts the rider on its spot of the raft as drawn there, like `CarriedFollowComponent`, so the rider's position needs no extra sync. `VisualSmoothingComponent.snap_position()` keeps the turning smooth. The owner's view turns with the raft.
- `Player.is_riding` rests walking, swimming, footsteps, sprint hunger and sprint noise. The interaction raycast skips the player's own raft, so riders hit past it.
- Getting off: the owner puts itself next to the hull, on the side it looks at. If the raft breaks, everyone stays where they are and falls into the water. `ForcedMoveComponent` takes a rider off before a teleport or fling.
- `EnemyAttackComponent.is_in_reach()` adds `raft_reach` (1 m, distance and height) for riders.
- `PaddlePoseComponent` (every peer): a rider with the paddle in the hand sits, on the `Paddle` blend of the AnimationTree (`paddling.fbx`, full body, under the swing and block layers). The stroke runs while `is_paddling`, which the owner sets from its keys and the synchronizer sends On Change; otherwise it waits. It lays the held model from the upper hand down through the lower one, held at `grip_point` along the model's Z and scaled like in the grip (`HeldItemComponent.set_posed()`, which also lets go of the first-person arm) For the owner it also moves the camera down by `camera_drop` and back by `camera_back`, because the clip leans back, and shrinks the own head bone away, which the stroke would swing through the camera. The aim ray moves forward as far, so reach stays the same.

Budget: one unreliable packet of about 40 bytes (72 with the relay's overhead) 10 times a second while it moves, about 0.7 KiB/s to each client, and one every 2 s while someone sits on a raft that lies still. An empty raft sends nothing. Calculated, not measured.

## UI

- `InventoryUI` (`Control`, `class_name InventoryUI`, root of `inventory.tscn`): toggles with the `inventory` action and switches the mouse mode, builds the hotbar and main grids from an exported `slot_scene`, refreshes on `inventory_changed`, draws the held item at the cursor, and drops the held stack when you click outside the panels (left click all of it, right click one). Binds itself on `Events.local_player_ready` (`InventoryComponent.find_in(player)`) and emits `Events.inventory_toggled`.
- `ui_theme.tres` (`src/ui/`) sets the Kenney Future font. It is assigned to every layer root (`HudRoot`, `PauseRoot`, `TransitionRoot`, `DebugRoot`) and to the `Reticle`, which lives outside them. Restyle the UI there. The inventory looks are type variations of `PanelContainer`: `InventoryPanel`, `InventorySlot`, `InventorySlotHovered` and `InventorySlotSelected`.
- `InventorySlotUI` (`PanelContainer`): emits `slot_clicked(index, button)`, draws icon, count and a durability bar on worn tools, `set_selected()` highlights the active hotbar slot and `set_hovered()` the one under the mouse. `key_text` is the key shown in the corner (hotbar only).
- `ItemTooltip` (`item_tooltip.tscn`, under `Inventory`): the name of the hovered item, shown while the inventory is open and the cursor holds nothing. `InventorySlotUI` emits `hover_changed(index, is_hovered)` and `InventoryUI` decides what to show. It is placed above the slot, not at the mouse, so controller focus can use it too. Local only, nothing is synced.
- Left click picks up, places, merges or swaps a stack. Right click takes half or places one. A double click gathers every stack of that item onto the cursor (`slot_double_clicked`). Dragging with the right button and a stack on the cursor puts one item into every slot the mouse passes, once per drag: `InventoryUI._drag()` looks for the slots itself, because controls get no mouse events while a button is held on another one.
- `InventoryHint` (`inventory_hint.tscn`, under `Inventory`): the line under the panel that says what a right click and the drop key do at the mouse, each with its icon. `InventoryUI._get_right_click_text()` and `_get_drop_text()` pick the texts; change them together with `InventoryComponent.click_right()` and `InventoryControlsComponent`.
- `MainMenu` (`Control`, `src/ui/main_menu.gd`, under `HudRoot`): has the name and color (`ProfilePicker`) on top. Hides itself when `using_multiplayer` is false. Host and Join stay disabled, with a `Status` label, until `Events.relay_authenticated`. Host and Join disable both buttons while in progress. On `Events.room_hosted` it swaps to `RoomInfo`: the room id in a read-only `LineEdit`, Copy (clipboard), the world seed, switches for friendly fire and keep inventory (write to `GameRules`) and Play (emits `Events.host_play_requested`, which starts the world). Join warns if the room id is empty, and on `Events.room_joined` it says that it waits for the host. `Events.world_started` shows "Building the island...", and the menu hides on `Events.local_player_ready`. On `Events.network_error` it shows the message in `Warning` and re-enables the buttons if a retry is possible. After a session ends it shows `NetworkHandler.take_disconnect_reason()` in `Warning` while the relay reconnects.
- `Reticle` (`Control`, `class_name Reticle`, `reticle.tscn`): lives under `Player/GUI`, hidden for players that are not local. `change_reticle()` swaps its texture.
- `PauseMenu` (`Control`, `src/ui/pause_menu.gd`, under `PauseRoot`): toggles with the `pause` action, frees or captures the mouse, pauses the tree in singleplayer only, and emits `Events.pause_toggled`. Quit closes the game.

## Sound

- `SoundData` (`Resource`): stream, volume, pitch and hearing distance. One file per sound in `src/resources/sounds/`; change volumes there. World sounds use an `AudioStreamRandomizer` with the pack's variants. Everything plays on the `SFX` bus.
- Sound files: only trimmed `.ogg` copies are in the project, in `assets/audio/sfx/<group>/` (`block`, `build`, `campfire`, `combat`, `food`, `items`, `knocked`, `player`, `trees`, `water`, `zombie`; `impact`, `interface` and `ui` are Kenney packs). The user drops new downloads in `assets/audio/sfx/new_sfx/`; once their `.ogg` copies are made, the originals are deleted (git history has the older ones). New files go in their group's folder the same way: the silence before the sound is cut (each starts about 12 ms before its attack), the tail after it too, and every file is levelled to the same loudness (loudest 100 ms at -14 dB RMS, peaks below -1 dB), so variants in one randomizer match and `SoundData.volume_db` sets the level. 3D sounds are mono. Loops (`heartbeat`, `fall_wind`, `swim_strokes`, `swim_tread`, `underwater`, `fire_crackle`) have their end crossfaded into their start and are imported with loop on; their `SoundData` uses the stream directly, without a randomizer.
- `LoopSound` (`common/scripts/loop_sound.gd`): plays one looping `SoundData` and fades it to a level from 0 to 1 (`set_level()`), stopping it and its `_process` while silent. `create_2d()` for the local player's own sounds, `create_3d()` for sounds at a player.
- `VoiceData` (`src/resources/voices/`): a voice's `hurt`, `death`, `knock_groan`, `revived_gasp` and `out_of_breath`. `VoiceComponent` (Player) holds the voice and plays a line from the head with `play(line)`; callers pick the peers. Every player has `male.tres` until skins can be picked; the skin choice will set it and has to sync it.
- `StateSoundComponent` (Player, every peer): the one-shot sounds of the knocked state (`knock_fall` and the groan, the gasp when getting up, `carry_pickup`, `carry_putdown`, `carry_breakfree`), `revive_kneel` for the reviver, and the death cry with `death_body`. It follows the existing synced events; events in its first second are a late joiner catching up and stay silent. Out of breath plays on the owning peer only, because stamina isn't synced, and not in deep water (drowning is silent). `KnockComponent.broke_free` fires on every peer just before `carrier_changed(null)`, so the put-down and the break-free sound can be told apart.
- `ToolData.swing_sound` plays with every swing (`ToolComponent`, every peer), `ToolData.hit_sound` when a swing lands on a player or enemy: the server sends one unreliable RPC from `MeleeComponent` and every peer plays the hit sound of the attacker's held tool. Bare hands: `swing_punch` and `punch_hit`; axe: `swing_tool` and `hit_flesh_sharp`; pickaxe: `swing_tool` and `hit_flesh_blunt`. Zombies should use the same `ToolData` sounds.
- `HeldItemComponent` plays `equip` (every peer) when the hand takes a tool, not in the first second after spawning.
- `OneShotSound.play_at(sound, parent, position)` plays a 3D sound and frees itself. It is local: every peer that should hear a sound has to play it.
- `UiSoundPlayer` (`src/ui/`, under `Systems`): all 2D one-shot sounds. It connects to every `BaseButton` and `InventorySlotUI` that enters the tree, to `Events` (also `local_player_respawned` for `respawn`), and to the local player's `hotbar_selection_changed`, `item_broke`, `item_picked_up` and `item_dropped`. New buttons get sounds by themselves.
- `FootstepComponent` (Player, every peer): one step per 2.6 m walked, matching the camera bob, a louder one after a fall, and `jump` when the model rises 0.15 m within 0.3 s of leaving the ground (a jump, not a step off a ledge). Crawling uses the same steps every 0.9 m, 6 dB quieter; a carried body makes none. It watches the smoothed model and the synced jump blend, so nothing extra is synced. Always grass for now.
- Local player only, 2D loops: `HeartbeatComponent` (knocked, faster as the bleed runs out, or below 25 health), `FallWindComponent` (from 10 m/s falling speed, full at 22 m/s) and `UnderwaterSoundComponent` (while the camera is below the surface).
- `SwimSoundComponent` (Player, every peer): `swim_strokes` while swimming faster than 0.8 m/s, `swim_tread` while floating, both at the water line, and a splash when the player starts swimming: none below 3 m/s falling speed, `splash` below 9 m/s, `splash_big` above. A knocked or dead body splashes but makes no strokes. It works from the smoothed model, so nothing is synced.
- `FloatComponent` (world items): `splash` when an item falls into the water faster than 2 m/s, on every peer by itself.
- Landing sounds: `item_land_wood` (logs, planks), `item_land_stone`, `item_land_metal` (axe, scrap metal) and `item_land_soft` (fish, meat).
- `ImpactSoundComponent` (world items): hits above 1.5 m/s, at most 4 per second, on every peer by itself.
- `HarvestEffectsComponent` plays the hit sounds and the fall of trees, and the hit and break sounds of rocks (`rock_mine`, `rock_dull` for the wrong tool, `rock_break`), with the effects it already shows. Trees: `tree_chop` with the axe, `tree_dull` with any other tool, `tree_punch` (the punch hits) with bare hands or an item that is no tool (`HarvestData.get_hit_kind()`, sent with every shown hit), `tree_leaves` with every hit (`extra_hit_sound`), and one `tree_fall` sound for the whole fall instead of a cut and a landing sound. `fall_sound` starts `fall_time - fall_impact_time` after the cut (0.68 s), so its crash at 0.82 s lines up with the landing.
- `LootableComponent` plays `box_open`, `barrel_open` or `chest_open` (rare chests) when a container opens, on every peer that has it built, then `loot_pop` once per item that comes out. The server rolls the items first and sends their count with the open.
- Zombies: `zombie_groan` now and then, `zombie_alert` when one spots a player and `zombie_death` (`ZombieVoiceComponent`), the player's grass footsteps (`StepSoundComponent`), and `swing_punch` and `punch_hit` for bare-handed hits (`EnemyData`), or the held tool's sounds.
- Pitch: every one-shot plays through an `AudioStreamRandomizer` with `random_pitch` (a factor up and down): 1.02 to 1.04 for voices, 1.03 to 1.05 for UI sounds, 1.04 to 1.12 for world sounds (the higher, the more often it repeats in a row). Loops have none.
- Campfire and food (0.34.0): `campfire_start` when a campfire is placed (`BuildData.place_sound`, with `build_place`) and when a log lights it again (`FireViewComponent.start_sound`), `fire_crackle` while it burns, `meat_cooked` at the piece each time one is done (`CookingViewComponent`, every peer, not for a late joiner), `bite` with every bite of eating.
- Potions (0.37.0): `drink` with every gulp, on every peer like `bite`. Its three variants are the three gulps of one file.
- Made but not used yet: `cloth_rustle`, `slow_breathing`, `metal_clink` (no place decided), `block_hit_metal` (for metal tools), and `chest_close`, `door_open`, `door_close`. Plank and metal building pieces use the existing material sounds.

## Graphics settings

Local to each player, never synced. High is the game as it was made; a settings menu (todo 59) only has to change values and call two functions.

- `GraphicsSettings` (`src/resources/settings/graphics_settings.gd`, a `Resource`): every option (vsync, fps limit, render scale and upscaler, anti-aliasing, shadow quality and distance, SSAO, SSIL, SSR, glow, volumetric fog, cloud quality, light distance, grass density and distance, tree distance, far tree distance) and `apply_preset()` for Low, Medium, High and Ultra. `save_to()` and `load_from()` use a `ConfigFile` section; a value with the wrong type is ignored, a missing one keeps its default.
- `Settings` (autoload, `src/core/autoload/settings.gd`): holds `graphics`, loads `user://settings.cfg` at start, applies what belongs to the whole game (viewport anti-aliasing and scaling, vsync, `Engine.max_fps`, the shadow map size and filter) in `apply_graphics()`, then emits `graphics_changed`. `save()` writes the file. A menu changes `Settings.graphics`, then calls `apply_graphics()` and `save()`. To try a preset without a menu, start the game with `-- --graphics=low` (medium, high, ultra).
- `GraphicsLevelComponent` (in the level, every peer): on `graphics_changed` it sets the `WorldEnvironment` effects, the sun's shadow (on, 2 or 4 splits, distance), the clouds' march steps and the sky's radiance size, and the terrain's grass density (times the level's own), grass and tree distance. The terrain rebuilds those chunks when a value changes, so it only sets changed ones.
- Lights follow `light_distance`: `NightGlowComponent` fades out over its last third, a campfire's light from 1.5 times as far.
- New graphics options: add the value to `GraphicsSettings` (and to the presets), apply it in `Settings` if it is global or in `GraphicsLevelComponent` if it belongs to the level.

| Preset | Render scale, AA | Shadows | SSAO, SSIL, SSR, fog | Clouds | Lights, grass, trees, far trees |
| --- | --- | --- | --- | --- | --- |
| Low | 0.75 FSR1, FXAA | 1024, 2 splits, 50 m | off, off, off, no volumetric | 24 steps, 64 radiance | 30 m, 0.5x 50 m, 110 m, 400 m |
| Medium | 1.0, FXAA | 2048, 2 splits, 80 m | off, off, on, no volumetric | 36 steps, 128 | 45 m, 0.75x 65 m, 140 m, 700 m |
| High | 1.0, MSAA 2x | 4096, 4 splits, 100 m | off, on, on, volumetric | 48 steps, 256 | 60 m, 1x 80 m, 160 m, 1300 m |
| Ultra | 1.0, MSAA 4x | 8192, 4 splits, 150 m | on, on, on, volumetric | 64 steps, 256 | 90 m, 1.5x 110 m, 220 m, 1300 m |

## Performance

Measured with `python tools/test/run.py perf` (headless, so CPU only): night, a campfire, 150 dropped items and 40 zombies chasing the player. It times every script's `_process` and `_physics_process` in its own scratch copy.

- Scripts take about 2 ms of a frame in that scene on the 2-core test machine; the physics step (40 zombies moving and bumping into each other, items they push awake) is most of the rest. `WalkerComponent` is the most expensive script because it runs `move_and_slide()`.
- 0.34.0: `find_in()` goes through `ComponentFinder` (children first, see above) instead of searching every model node; silent `LoopSound`s stop processing.
- Rendering can't be measured there; its costs are in the graphics settings (SSIL, SSR, volumetric fog, the ray-marched clouds and the shadows are the expensive ones).

## Terrain and world (`terrain.gd`)

Two parts: `IslandShape` says how high the ground is and where forests are, `Terrain` builds it. Editor and every peer, all from the world seed, see World start and seed.

- **`IslandShape`** (`common/scripts/island_shape.gd`, a `Resource`; the island is `src/resources/island_definitions/main_island.tres`): only math, no nodes. `get_height()` is metres above the sea, `get_tree_share()` is 1 in a forest and `meadow_trees` in a meadow, `get_mountains()` and `get_lakes()` give middles and radii. Everything comes from `island_seed`: the coast (distance from the middle bent by noise), hills, 2 mountains (42 to 70 m, ridges make the cliffs) and up to 3 lakes. Mountains and lakes keep clear of the middle, the shore and each other. `shore_width` gives a shore in metres instead of a part of the radius, for small islands.
- **`IsolatedIslands`** (`common/scripts/isolated_islands.gd`, a `Resource`; `isolated_islands.tres`, what each looks like is `isolated_island.tres`): 3 to 6 small `IslandShape`s around the main one, which the terrain raises out of the sea floor (`Terrain.isolated_islands`, optional). Each is moved along its own direction until the swim is as long as `gap` says, measured between the places where players can stand, not between the dry shores. `gap` is 80 to 95 m; a full stamina bar covers about 90 m of calm swimming and 115 m sprinting. Measured on 100 seeds in 0.44.0: 3 to 6 islands every time, the swim 85 m at the median and 97 m at most, 95 % at least 71 m; a few are shorter, down to 17 m (todo 186). `Terrain.get_isolated_islands()` gives the middle (x, y) and reach (z) of each, the largest first; no land of the main island is inside that circle. Everything that needs the forest share asks `Terrain.get_tree_share()`, not the shape.
- **Size:** the map is 1536 m (`Terrain.MAP_SIZE`), the island about 800 m across (45 to 52 ha). Land of the main island reached 536 m from the middle at most on 60 islands, the isolated ones stay within 700 m (`farthest`). The current starts at 710 m and is strongest at 750 m (`WaterComponent`).
- **Heights:** `Terrain` works out the grid once (4 m squares, 385 x 385 corners) and everything reads it. `get_height()` is the ground as it is drawn and stood on, `get_normal()` its direction. There is no second, smoother height anymore.
- **Ground:** 144 chunks of 128 m, always all there, so the engine only draws the visible ones. `terrain.gdshader` paints steep and high ground as rock. Not saved into `map.tscn`.
- **Collision:** one `HeightMapShape3D` for the whole island.
- **Ocean:** `update_water()` creates a large plane at `sea_level` using `water_material` (`water.gdshader`: depth-based color, shoreline foam, ripples; uses the Godot 4.3+ reversed-Z depth formula). It is also the water of the lakes.
- **Streaming:** `_process` runs every 0.1 s. Trees (32 m chunks) and grass (16 m chunks) are built only near the camera, a few per update, nearest first; far chunks are freed. Chunks are seeded by cell and seed, so they regenerate identically. `stream_chunks()` does this for rocks, loot and graves too.
- **Around other players:** solid chunks (all but grass) are also built on the server within 64 m of every other player, because it moves the zombies and items there. `ChunkAnchorComponent` on the player marks the spot. About 12 chunks of each kind per far away player.
- **Far trees:** `FarTreesComponent` draws every tree without a real chunk as a `MultiMesh` per 32 m cell, with the tree's own model at its lowest detail, no shadows and no collision. It follows `tree_chunk_built`, `tree_chunk_freed` and `tree_removed`, so a cell shows one or the other and cut trees are gone in the distance too (without a stump). All cells are built once, 16 a frame.
- `shape_changed` is emitted when the ground is rebuilt, so `RockFieldComponent` can place its rocks again, `trees_changed` when other trees grow. `get_stream_center()` is the point chunks are built around.
- **Placement rules:** height range (trees and grass stop at 38 m), minimum flatness, and `sea_level + beach_height` so the beach stays bare.
- **Grass:** `grass.gdshader` (cull disabled, color gradient along UV.y, per-tuft variation, wind sway, matte lighting). Tuft mesh is built in code (3 blades of 3 triangles).
- **Trees:** scene instances of `Tree` (`Node3D`, `tree.gd`, `class_name TreeObject`, child `MeshInstance3D`) so scripts and collision can be added. Origin must be at the base of the trunk. `get_tree_transforms()` is remembered per cell; don't change the array it returns.
- **Options:** `terrain_casts_shadow` (off by default), `grass_density`, `grass_view_distance`, `trees_per_hectare` (of forest), `tree_view_distance`.
- **Cost:** building the islands takes about 0.4 s on the 2-core test machine, all placing together about 0.1 s.
- The distance fog in `map.tscn` is depth fog: none up to 300 m, growing to `fog_density` (here the most there is, 0.6) at 1500 m, so the isolated islands stay clear.
- Changing the shape changes the island of every seed, so all players need the same build.

### Statues

- `StatueFieldComponent` (under `Terrain`, editor and every peer, from the world seed, nothing synced): statue 0 on the main island, 150 to 330 m from the middle, and 1 to 3 on the three largest isolated islands, looking at the main one. They are landmarks, so all four always exist and are not streamed. `get_statue(id)`, `get_statue_transform(id)`.
- Placed after the trees and before everything else. `RockFieldComponent.is_clear()` includes them, so whatever asks it stays 4 m away.
- `statue.tscn` is only the model with a stone color and a convex collision shape. The prompt and the key parts come with todo 138. The import settings of `statue.fbx` skip the camera and the light that are in the file; keep that when the model is replaced.

## Day and night

The clock is synced, everything that shows it is worked out from it on each peer.

- `DayNightComponent` (in the level, every peer): one number, the seconds since the first sunrise. `get_day()`, `is_night()`, `get_sun_direction()` and `get_daylight()` (1 by day, 0 at night) come from it. Find it with `DayNightComponent.find_for(node)` and null-check it; a level without one has no day and night. Lengths and `start_time` are exported; set `start_time` to about 400 in `map.tscn` to look at sunset and night.
- `phase_changed(day, is_night)` fires on every peer at sunset and sunrise, once each, and once when the clock starts. Server code (zombies) listens to it there. A correction that goes back over sunset doesn't repeat it.
- The host's clock starts with the level, which is built when the host presses Play. A client asks for the time every 2 s until the host answers (reliable), then counts by itself. The host sends its time every 10 s (unreliable), which corrects drift and lost packets. That is one small packet per peer. Network delay is not compensated.
- `set_time()` (server) moves the clock for everyone, for tests and for sleeping later. It announces the phase again.
- It stands still while a singleplayer game is paused.
- `SkyLightComponent` (in the level, visual): one `DirectionalLight3D` is the sun and then the moon. They swap while the light is faded out at the horizon. At night the ambient light comes mostly from `night_ambient_color` instead of the sky, which is nearly black; raise `night_ambient_energy` for brighter nights.
- `NightGlowComponent` (an `OmniLight3D` without shadows, under the player's `Root`): fades in with the dark. It sits under the visual model, so it moves smoothly for remote players. Put one on every new living entity, above the head.
- `DayLabel` (`src/ui/`, under `HudRoot`): the day number, top right.

## Zombies

Server-authoritative: the server moves, senses and decides; the other peers show it. Only events are sent, plus position and rotation at 10 Hz.

```
Zombie (CharacterBody3D, zombie.gd, layer 3 "Enemy", mask 1 and 3)
- Root                   (the player's model and skeleton, a zombie skin; HandAnchor on the right hand; NightGlowComponent at 0.2)
- CollisionShape3D
- AnimationPlayer        (the zombie clips)
- MultiplayerSynchronizer (position and rotation, Always, 10 Hz)
- Components             (BodyVariationComponent, HealthComponent, VisualSmoothingComponent, SensesComponent,
                          WalkerComponent, WeaponHolderComponent, EnemyAttackComponent, ZombieAnimationComponent,
                          ZombieBrainComponent, ZombieSwimComponent, ZombieDrownComponent, ZombieVoiceComponent,
                          StepSoundComponent, LootDropComponent, ItemPusherComponent)
```

- `Zombie` holds what the components share: `data` (`EnemyData`, `src/resources/enemy_definitions/zombie.tres`), `spawn_seed`, `size`, `is_dead`, and the injected `level_manager` and `entity_spawner`. `EntitySpawner.spawn_zombie(at, seed)` (server) spawns one on every peer.
- `BodyVariationComponent` (every peer, before the `HealthComponent` enters the tree): from the seed, the size (0 to 1) sets the health (90 to 140), the scale (0.9 to 1.1) and the drops (1 or 2 meat); the damage (14 to 20) and the skin (zombie A or C) are random. Nothing is sent: every peer gets the same numbers.
- `SensesComponent` (server): every 0.3 s, the player it can see (30 m, 70 degrees to each side, nothing on layer 1 in between) or feel (4 m all around). Noises come from `NoiseMakerComponent` on the player (server): an accepted swing or getting hurt carries 30 m, sprinting faster than 6.5 m/s 15 m (`SensesComponent.make_noise()`). It forgets a target after 8 s without seeing or hearing it. Knocked and dead players are ignored.
- `ZombieBrainComponent` (server decides, one reliable RPC per change of `state` to every peer, late joiners ask): `EMERGING` (the burrow-up clip), `WANDER` (shambles at 1.6 m/s, goes to noises and to tools within 8 m), `ALERT` (the scream, at most every 20 s; a player noticed during `EMERGING` gets it once the climb is over), `CHASE` (runs at 6.5 m/s), `ATTACK`, `STAGGER` (1.2 s after a parry), `BURROW` (the burrow-up clip backwards, then it is freed) and `DEAD` (no collision, the body goes after 8 s). After sunrise each one burrows at a random moment within 60 s, but only once it chases nobody. A dead or burrowing zombie drops its tool.
- `WalkerComponent` (server): walks straight to a point with gravity, turns at 6 rad/s, steps aside for a second when it is stuck, and stops at water deeper than 1 m, unless `can_swim` is set (the brain sets it while chasing or attacking) or it already swims. No pathfinding. While `ZombieSwimComponent` says it swims, the velocity comes from there and the speed is capped at `EnemyData.swim_speed`.
- `ZombieSwimComponent` (every peer sets `Zombie.is_swimming` from the synced position, like `SwimComponent`; the server asks for the velocity): floats the feet 2.1 m below the surface (0.3 m for a dead body), rises at up to 3 m/s, drags like the player's, and adds `WaterComponent.get_current()` so the current pushes a living zombie back from 560 m out (it swims at 2.5 m/s, the current is 7 m/s at full strength). `get_shore_point()` is a point 8 m towards the island; a swimming zombie that chases nobody walks to it (`ZombieBrainComponent._wander`). It never goes into deep water unless it chases, and doesn't burrow while it swims. Nothing new is synced. It swims back to the closest island (`WaterComponent.get_nearest_island()`).
- `ZombieDrownComponent` (server): deep water for `EnemyData.drown_time` (30 s) kills it with `DamageKind.DROWN` (so it doesn't flinch); the time runs out twice as fast on land. It drops its loot and its tool like any death, and the body floats.
- `EnemyAttackComponent` (server): within 2.6 m it plays a random `MeleeMove` (`EnemyData.moves`: animation, hit times, damage factor, speed). Every hit time it checks the target is still in reach (+0.8 m) and in front, calls `BlockComponent.receive_hit()`, then `apply_damage()`. The damage is the zombie's own or the held tool's, whichever is higher, times the move's factor (moves with 2 or 3 hits do 0.6 or 0.4 each). A parry ends the move and staggers the zombie. If the target leaves the game, the move plays to its end and hits nothing. In the water the move is `swim_attack_speed` (0.6) as fast and does `swim_damage_factor` (0.5) of the damage; `move_started` carries the speed scale for the animation. Every peer gets the move (reliable) for the animation and the swing sounds, and an unreliable RPC for the hit sound.
- `WeaponHolderComponent` (server takes and drops through `EntitySpawner`, every peer shows): holds one item with `ToolData` (not bare hands) at `HandAnchor`, placed with the item's `held_*` values like a player holds it. The tool keeps its durability: zombie hits don't wear it, and it drops with the wear it had.
- `LootDropComponent` (server): the drops of `EnemyData` when it dies, and its `bonus_drops`.
- `ZombieAnimationComponent` (every peer): one idle, walk, run and death clip per zombie from its seed. Walk and run follow the speed of the smoothed visual model (so nothing is synced for them), scaled to the clip speeds. In deep water it plays the player's `swimming/swim` (scaled to the speed) or `float/float` clips, which share the skeleton, and the `StepSoundComponent` is silent (it reads `Zombie.is_swimming`). One-shots: the burrow-up (1.5x, backwards for burrowing), the scream (1.3x), the attacks, the death (holds its last frame). A `HIT` from `HealthComponent.damaged` plays one of the two hit clips at 1.3x while wandering, chasing or staggered, and the legs take over again after `hit_time` (0.6 s); it never cuts an attack, the scream or a state clip short. The brain is not told, so a hit doesn't slow or stop the zombie.
- `ZombieSpawnerComponent` (`Systems`, server): at night, keeps `min(3 + 1 per night after the first, 8)` zombies per living player out at once, at most 32 in total, spawning one every `night_length * 0.4 / count` seconds (±40%). Each comes out 10 to 30 m from a random player and at least 10 m from all of them: from a grave in range three times in four, otherwise from open ground (`GraveFieldComponent.find_spawn_spot()`). Zombies that die are replaced during the night. On a level change it frees them.
- Players collide with zombies (player mask 1 and 3) and their `InteractionRaycast` sees them (mask 7), so swings and the block prompt reach them. `MeleeComponent.is_facing_fighter()` is now true for anything in reach with health left.
- Budget: 32 zombies at 10 Hz is about 10 KiB/s to each client (under a sixth of the relay's cap), plus one reliable RPC per state change and per attack. Not measured over the relay.

### Graves

- `GraveFieldComponent` (under `Terrain`, editor and every peer, `@tool`, like the loot field): 10 graveyards of 4 to 10 graves in rows (up to 4 a row, 3.2 by 5.2 m, a little disorder) and 24 lone graves, on flat land above the beach, clear of rocks, trees, containers and 25 m around the player spawn. Every grave is `grave.tscn` (a StaticBody3D whose box is fitted to the stone) with a random headstone and, for most, a bed or a bordered bed in front, all at 3x scale. Players walk over the beds. Streamed in chunks of 32 m.
- Every isolated island also gets a small graveyard (`graves_per_island`, 2 to 5).
- `find_spawn_spot()` and `get_grave_transform()` work everywhere, also where no chunk is built. Zombies come out of the middle of the bed.
- Changing the grave, loot, rock, tree or terrain settings changes where graves are, so all players need the same build.

## Sky and clouds

- `Map/WorldEnvironment` uses a `Sky` whose material is `res://src/resources/environment/sky_clouds_material.tres`, a `ShaderMaterial` with `res://src/shaders/sky_clouds.gdshader`. `Sky.process_mode` is Incremental: the shader uses `TIME` and `POSITION`, so the radiance map changes every frame, and Incremental spreads that update over several frames.
- The shader draws two cloudless panoramas through `SKY_COORDS`, then volumetric clouds over them: `blue_sky.png` by day and `night_sky.png` at night, faded by `night`. Clouds drift from each peer's own `TIME`, so they are not synced (todo 49).
- `blue_sky.png` has the sun painted at the horizon. `day_sky()` uses its left edge all around and moves the painted glow to `sun_direction`, plus a small sun disc. The moon is painted in `night_sky.png` and stays there; `SkyLightComponent.moon_panorama_uv` says where, so the moonlight comes from it. Change it with the image.
- `night_sky.png` is 16384 x 8192. Its import is limited to 8192 and compressed (BPTC); uncompressed it would take about 500 MB of video memory.
- Clouds are ray-marched through a shell 450 to 1100 m up (low and small-scale on purpose, so walking around the island visibly shifts the clouds), curved with `planet_radius` so the layer drops towards the horizon. The ray starts at the camera's world `POSITION`, so clouds have real parallax.
- Density: a 2D weather map sets local coverage and how tall clouds grow; a cumulus height profile gives flat bases and rounded tops; a 3D inverted cellular FBM (`cloud_shape_volume`, 64^3) gives the billowy shape; a 3D simplex FBM (`cloud_detail_volume`, 32^3) erodes edges into wisps (skipped for far clouds and light rays). Everything moves with `wind` (m/s).
- Lighting per sample: a 5-step march towards the sun (Beer's law with a multiple-scattering approximation and a powder term), a two-lobe Henyey-Greenstein phase (bright silver lining towards the sun), and height-based skylight. Integration is energy-conserving. Distant clouds fade into `haze_tint` (aerial perspective) and are cut off at `max_distance`.
- Cost: clouds are marched in the quarter resolution pass (`use_quarter_res_pass`) and blended into the full resolution sky. The radiance cubemap pass uses `cubemap_steps` (16), 2 light steps and no detail. Quality knobs are in the `quality` group.
- The cloud light comes from `light_direction`, `light_tint` and `light_strength`, set every frame by `SkyLightComponent`. The material is shared, so don't use it in a level without one unless its defaults (a fixed day) are fine.
- Clouds are not drawn below the horizon; the ocean covers that part of the sky, and water reflections pick up the clouds through the sky radiance and SSR.

## Names, chat and commands

- `Settings.player` (`PlayerProfile`): the name, color index and install id of this computer, saved in `user://settings.cfg`. `ProfilePicker` in the main menu edits it and saves on Host or Join. The install id is random, made once, and only sent to the host. Two game windows on one PC share it, so a ban hits both.
- `PlayerRoster` (in `Systems`, group `player_roster`, `find_for(node)`): who is in the session. A client sends its profile to the server every 2 s until it is on the list. The server cleans the name, makes it unique and sends the whole list to everyone on every change, so the next one fixes a lost one. `changed` comes on every peer, `player_joined` and `player_left` only on the server. `get_info(id)` and `get_body(id)` work on every peer, also in singleplayer (id 1).
- Kick and ban: the server takes the player off the list, tells the client why (it leaves by itself through `NetworkHandler.leave_session()`), and asks the relay to kick it if it is still there after 1 s.
- `ChatSystem` (`chat_system.tscn`, in `Systems`, group `chat_system`): `send(text)` on any peer. The server cleans it, allows 5 messages at once and then 1 per second for each client, and sends one RPC per message. `announce()` tells everyone, `reply()` one player. Every peer gets `message_received(sender, text)` and `notice_received(text)`.
- `ChatAnnouncer` (server, multiplayer): joined, left, knocked down and died.
- `ChatCommands` (server) checks and runs commands. To add one, call `commands.add(ChatCommand.new(name, usage, description, action, access))` in one of the nodes under it, or in a new node there. The action takes `CommandArguments` and returns the answer for the caller: an empty text shows the usage, `ANNOUNCED` nothing. `take_player()` handles names with spaces, `me` and the beginning of a name; `take_players()` also `all`.
- Commands go through the same components as the game. `/god` (host only) is `GodModeComponent.set_enabled()`. `/tp` and `/fling` use `ForcedMoveComponent`, which asks the owning peer to move, because it controls its own position. `/spawn` uses `ZombieSpawnerComponent.spawn_near()` and never goes over its `total_cap`.
- God mode: `GodModeComponent` on the player. The server sets `HealthComponent.is_invulnerable` and sends `Player.is_god` to every peer with one reliable RPC; late joiners ask for it. `MovementComponent` flies while it is set (`jump` up, `crouch` down, `sprint` faster, still colliding), and the drop after it ends doesn't count as a fall. `StaminaComponent` spends nothing, `HungerComponent` stands still, `SensesComponent` ignores the player and `SwimComponent` never floats it. A knocked player is revived, `/kill` turns it off, and `/fling` refuses a flying player.
- `ChatBox` (under `HudRoot`): opens with the `chat` action, shows the mouse and emits `Events.chat_toggled`, which sets `Player.is_typing` on the local player. Input that is polled (`Input.is_action_pressed()`) sees keys that a text field takes, so every component that polls keys must check `is_typing` or the captured mouse. The pause and quit keys are read in `_unhandled_input()` for the same reason.
- `OverheadComponent` follows the visual model's head on the other peers, lower while the player lies down. `NameTagComponent` and `HeadPopupComponent` (`Label3D`, no depth test, fade out at 25 m) hang under it. `HeadPopupComponent.show_text()` replaces what was there and fits the speech bubble around it: a quad with `speech_bubble.gdshader`, which draws the box, border and tail itself. Its colors are on the material in `overhead_component.tscn`.
- Tests: `python tools/test/run.py chat`, screenshots with `chat-shots`.

## Testing without the editor

Claude Code runs the affected suites for each batch (see Workflow in `CLAUDE.md`).

Used to check systems before they are committed. Not part of the game. The scripts live in `tools/` (see `tools/README.md`): `python tools/test/run.py knock` (knocked state, revive, carry, late join), `death` (death, drops, respawn, packet budget), `stamina` (sprint drain, refill, exhaustion), `swim` (swimming, drowning, the current, floating items, towing), `block` (blocking, parrying, guard break, counter hit, the shared right click), `items` (merging, item sync, lost batches, late joiners, against a simulation of the relay's limits in `relay_sim.gd`), `inventory` (double click, dragging, the held drop key, the same inventory on both sides, refused and forged actions, lost packets, races, wear, death, traffic), `daynight` (the clock, the light, the glow, the day label, late joiners), `food` (hunger, starving, eating, potions, placing, fuel, the stand, cooking, breaking, refused requests, late joiners), `loot` (what containers and zombies drop, crystals as items, opened and picked up by a client, late joiners), `forage` (where plants grow, picking, regrowing, seeds, bushes that slow, mushroom effects, luck, the health bar's trail, client and late joiner), `chat` (names, player list, name tags, typing without acting, popups, every command, permissions, kick and ban), `settings` (presets, the level and lights following them, the config file), `perf` (what scripts cost in a heavy scene), `zombies` (graves, the night count, emerging, hearing, chase, attacks and blocks, tools, drops, burrowing, pushing items, every peer, late joiners), `shots` (knocked screenshots) and `preview` (animation contact sheets). Needs Python 3.9+ and a Godot 4.8 binary (`--godot` or `GODOT`).

- The runner copies the project to a scratch folder and adds a test-only overlay there, never in the real project: a test autoload (`res://_test/suite.gd`), `NetworkHandler` skipping the relay, and the mouse-captured checks of the revive, carry and give-up components switched off. A suite runs as several Godot processes (singleplayer, host, client, late joiner) on direct ENet and prints PASS and FAIL lines. This does not use the NodeTunnel relay, so relay bandwidth limits are not covered (todo 73).
- To test a new system, add checks to a suite (or a new suite file and an entry in `SUITES` in `run.py`). Run a scene with an autoload, not a `-s` script: `-s` scripts get no autoloads (`Events`, `NetworkHandler`). Only `preview` uses `--script`, because it needs none.
- Send key presses with `Input.parse_input_event()`, not `Input.action_press()`, or `is_action_just_pressed()` can miss them.
- Software rendering is slow: for `shots` on Linux without a display the runner uses `xvfb-run` and a flat sky in the scratch copy.
- After changing resources from outside the editor, the runner re-scans the scratch copy (`--headless --editor --quit`) when files changed. A stale import cache gives false "invalid UID" warnings.
- Movement runs in the physics step, so code that detects motion (footsteps, bob) must look at a short time window, not a single frame; at high fps most frames show no movement. `FootstepComponent` uses `STILL_TIME` for this.

## Decisions

- The ground collides as one `HeightMapShape3D`, scaled evenly by the grid size. Tested against the drawn triangles: no difference. It replaced a trimesh, which had to be saved or built triangle by triangle.
- Lakes are dug below the sea level, so the one sea plane is their water and swimming, drowning and floating items work without anything extra. A lake above the sea would need its own water.
- Chunk-streamed trees and grass instead of one big node, because a single `MultiMesh` could not be culled. Trees are scene instances, not a `MultiMesh`.
- Overflow items are never destroyed: a pickup leaves what doesn't fit in the world, and closing the inventory drops what the cursor can't put back.
- The host validates pickups, and removal has one path.
- The server owns every inventory, and the owner predicts its own actions, so nothing waits for the relay. Corrections are silent.
