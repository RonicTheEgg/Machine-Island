class_name LevelManager extends Node

## Emitted on every peer just before the current level is freed, on a level
## change or reload. Not emitted for the first load.
signal level_unloading
## Emitted on every peer once a level is loaded and in the tree.
signal level_loaded

const MAP : String = "uid://da006typw56tx"
const PLAYER_SCENE_UID : String = "uid://caowp2dboeup2"
const TEST_LEVEL_01 : String = "uid://cct58u775whft"
## Spots for players around the spawn marker in multiplayer: rings of SPOTS_PER_RING.
const SPAWN_SPOTS : int = 16
const SPOTS_PER_RING : int = 8
## Distance between the rings, and of the first one to the marker, in metres.
const RING_DISTANCE : float = 1.5
## Someone this close to a spot stands on it, in metres. Less than the 1.15 m
## between two neighbours.
const SPOT_TAKEN_DISTANCE : float = 1.0
const PLAYER_HEIGHT : float = 3.1

## Given to the singleplayer player so it can spawn and remove world items.
@export var entity_spawner : EntitySpawner

var player : Player = null

# Kept in memory, so starting a world only has to build it.
var _map : PackedScene = null
var _current_level : BaseLevel = null

@onready var level_root: Node3D = %LevelRoot
@onready var entity_root: Node3D = %EntityRoot
@onready var effect_root: Node3D = %EffectRoot

@onready var hud_root: Control = %HudRoot
@onready var pause_root: Control = %PauseRoot
@onready var transition_root: Control = %TransitionRoot
@onready var debug_root: Control = %DebugRoot

func _ready() -> void:
	if !NetworkHandler.using_multiplayer:
		print("not using multiplayer")
		_init_player()
	_map = ResourceLoader.load(MAP, "PackedScene") as PackedScene

## Every peer. WorldStarter calls it with the same seed everywhere.
func load_level(level_scene : String, world_seed : int) -> void:
	_deferred_load_level.call_deferred(level_scene, world_seed)

## True once a level is loaded and in the tree.
func has_level() -> bool:
	return is_instance_valid(_current_level) and _current_level.is_inside_tree()

## The loaded level, or null.
func get_level() -> BaseLevel:
	return _current_level if has_level() else null

## Every peer, for the players it may move. In multiplayer each player has its own
## spot (Player.spawn_spot) and takes the next free one while someone stands there.
func place_player_at_level_spawn(player_instance : Player) -> void:
	if player_instance == null:
		push_error("Cannot place player cuz its null")
		return
	if _current_level == null:
		push_error("Cannot place player cuz no level")
		return

	var spawn : Vector3 = _current_level.get_default_player_spawn()
	if NetworkHandler.using_multiplayer:
		spawn = get_spawn_position(_find_free_spot(player_instance))

	player_instance.velocity = Vector3.ZERO
	player_instance.global_position = spawn
	player_instance.reset_physics_interpolation()

## Where a spawn spot is. Needs a loaded level.
func get_spawn_position(spot : int) -> Vector3:
	var ring := spot / SPOTS_PER_RING + 1
	var angle := (spot % SPOTS_PER_RING) * (TAU / SPOTS_PER_RING)
	var at := _current_level.get_default_player_spawn() + Vector3(cos(angle), 0.0, sin(angle)) * ring * RING_DISTANCE
	# Only the ground of the first ring is sure to be flat.
	if ring > 1:
		at.y = _current_level.get_ground_height(at) + 0.1
	return at + Vector3.UP * 0.1

# The player's own spot if all are taken.
func _find_free_spot(player_instance : Player) -> int:
	for i : int in SPAWN_SPOTS:
		var spot := (player_instance.spawn_spot + i) % SPAWN_SPOTS
		if !_is_spot_taken(get_spawn_position(spot), player_instance):
			return spot
	return player_instance.spawn_spot

func _is_spot_taken(at : Vector3, by_other_than : Player) -> bool:
	for node : Node in entity_root.get_children():
		var other := node as Player
		if other == null or other == by_other_than or other.is_dead or other.is_queued_for_deletion():
			continue
		var away := other.global_position - at
		if Vector2(away.x, away.z).length() < SPOT_TAKEN_DISTANCE and absf(away.y) < PLAYER_HEIGHT:
			return true
	return false

func _init_player() -> void:
	var player_scene : PackedScene = ResourceLoader.load(PLAYER_SCENE_UID) as PackedScene
	if player_scene == null:
		push_error("Could not load player: " + PLAYER_SCENE_UID)
		return
	
	player = player_scene.instantiate() as Player
	if player == null:
		push_error("Loaded player scene doesn't extend player or DNE: " + PLAYER_SCENE_UID)
		return
	
	player.level_manager = self
	player.entity_spawner = entity_spawner
	if entity_spawner == null:
		push_error("LevelManager has no entity_spawner assigned")
	entity_root.add_child(player)

func _deferred_load_level(level_scene_uid : String, world_seed : int) -> void:
	if is_instance_valid(_current_level):
		level_unloading.emit()
		_current_level.queue_free()
		_current_level = null
		await get_tree().process_frame
	
	var new_level_packed : PackedScene = ResourceLoader.load(level_scene_uid, "PackedScene") as PackedScene
	if new_level_packed == null:
		push_error("Could not load level as packed scene: " + level_scene_uid)
		return
	
	var new_level : Node = new_level_packed.instantiate()
	
	if not new_level:
		push_error("Could not instantiate new level " + level_scene_uid)
		return
	
	if not new_level is BaseLevel:
		new_level.free()
		push_error("Loaded level does not extend BaseLevel or DNE")
		return
	
	# Before it enters the tree, so everything is generated only once.
	var seed_component := WorldSeedComponent.find_in(new_level)
	if seed_component:
		seed_component.apply(world_seed)
	_current_level = new_level as BaseLevel
	level_root.add_child(_current_level)
	level_loaded.emit()
	
	if !NetworkHandler.using_multiplayer:
		place_player_at_level_spawn(player)
