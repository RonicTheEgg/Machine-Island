class_name LevelManager extends Node

## Emitted on every peer just before the current level is freed, on a level
## change or reload. Not emitted for the first load.
signal level_unloading
## Emitted on every peer once a level is loaded and in the tree.
signal level_loaded

const MAP : String = "uid://da006typw56tx"
const PLAYER_SCENE_UID : String = "uid://caowp2dboeup2"
const TEST_LEVEL_01 : String = "uid://cct58u775whft"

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

func place_player_at_level_spawn(player_instance : Player) -> void:
	if player_instance == null:
		push_error("Cannot place player cuz its null")
		return
	if _current_level == null:
		push_error("Cannot place player cuz no level")
		return

	var base_spawn : Vector3 = _current_level.get_default_player_spawn()
	var offset := Vector3.ZERO

	if NetworkHandler.using_multiplayer:
		# Spread players in a small circle around the spawn marker based on peer ID
		var angle := float(player_instance.name.to_int() % 8) * (TAU / 8.0)
		offset = Vector3(cos(angle) * 1.5, 0.1, sin(angle) * 1.5)

	player_instance.velocity = Vector3.ZERO
	player_instance.global_position = base_spawn + offset
	player_instance.reset_physics_interpolation()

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
