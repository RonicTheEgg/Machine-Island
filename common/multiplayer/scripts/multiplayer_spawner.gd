class_name EntitySpawner extends MultiplayerSpawner
## Spawns players, zombies and structures into EntityRoot. The server decides every spawn and
## despawn; spawn_function runs on all peers. Gives each of them its level_manager
## and entity_spawner references before it enters the tree. Items go through ItemSync.

@export var network_player : PackedScene
@export var main_game : MainGame
@export var level_manager : LevelManager
@export var item_sync : ItemSync
@export var zombie_scene : PackedScene

var _next_zombie_id : int = 1
var _next_structure_id : int = 1

func _ready() -> void:
	if !main_game:
		push_error("main game not found in multiplayer spawner")
	spawn_function = _spawn_entity
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if !level_manager or !item_sync:
		push_error("level manager or item sync not found in multiplayer spawner")

func _on_peer_disconnected(id: int) -> void:
	if !multiplayer.is_server():
		return
	var player := get_node(spawn_path).get_node_or_null(str(id))
	if player:
		player.queue_free()

## Server. Puts a peer's player into the world, once. WorldStarter calls it when
## that peer has built the level.
func spawn_player(id : int) -> void:
	if !multiplayer.is_server() or has_player(id):
		return
	var player := spawn({"type": "player", "id": id, "spot": _pick_spawn_spot()}) as Player
	if player:
		level_manager.place_player_at_level_spawn.call_deferred(player)

## Every peer. True if this peer's player is in the world here.
func has_player(id : int) -> bool:
	return get_entity_root().has_node(str(id))

## The node spawned entities are added to (EntityRoot).
func get_entity_root() -> Node:
	return get_node_or_null(spawn_path)

## Server and singleplayer. Puts an item into the world. Returns null on failure.
func spawn_dropped_item(scene_path: String, pos: Vector3, vel: Vector3, qty: int, durability: int = -1) -> Node:
	return item_sync.spawn_item(scene_path, pos, vel, qty, durability)

## Server and singleplayer. Takes an item out of the world.
func remove_world_item(item: Node) -> void:
	item_sync.remove_item(item)

## Every peer. All items lying in the world.
func get_world_items() -> Array[RigidBody3D]:
	return item_sync.get_items()

## Server and singleplayer. Sets an item moving, for a body that walks into it.
func push_world_item(item: RigidBody3D, velocity: Vector3) -> void:
	item_sync.push_item(item, velocity)

## Server and singleplayer. Puts a zombie into the world at a position. Its size,
## health and look come from seed_value on every peer. Returns null on failure.
func spawn_zombie(at: Vector3, seed_value: int) -> Zombie:
	var data := {"type": "zombie", "id": _next_zombie_id, "seed": seed_value, "position": at}
	_next_zombie_id += 1
	if NetworkHandler.using_multiplayer:
		return spawn(data) as Zombie
	var zombie := _spawn_entity(data) as Zombie
	if zombie:
		get_entity_root().add_child(zombie)
	return zombie

## Server and singleplayer. Builds a structure. Returns null on failure.
func spawn_structure(build: BuildData, at: Vector3, yaw: float) -> Structure:
	var data := {"type": "structure", "id": _next_structure_id, "scene": build.scene_path, "position": at, "yaw": yaw}
	_next_structure_id += 1
	if NetworkHandler.using_multiplayer:
		return spawn(data) as Structure
	var structure := _spawn_entity(data) as Structure
	if structure:
		get_entity_root().add_child(structure)
	return structure

## Server and singleplayer. Throws items up out of a place, one by one.
func scatter_item(item: ItemData, amount: int, at: Vector3) -> void:
	for i: int in amount:
		var outwards := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		spawn_dropped_item(item.world_scene_path, at + outwards * 0.5 + Vector3.UP, outwards * 1.5 + Vector3.UP * 2.5, 1)

# Server. The lowest spot no player has. A player who leaves frees theirs.
func _pick_spawn_spot() -> int:
	var taken : Array[int] = []
	for node : Node in get_entity_root().get_children():
		var player := node as Player
		if player and !player.is_queued_for_deletion():
			taken.append(player.spawn_spot)
	for spot : int in LevelManager.SPAWN_SPOTS:
		if !taken.has(spot):
			return spot
	return taken.size() % LevelManager.SPAWN_SPOTS

func _spawn_entity(data: Dictionary) -> Node:
	match data.get("type", ""):
		"player":
			var player := network_player.instantiate() as Player
			player.name = str(data["id"])
			player.level_manager = level_manager
			player.entity_spawner = self
			player.spawn_spot = data["spot"]
			return player
		"zombie":
			var zombie := zombie_scene.instantiate() as Zombie
			zombie.name = "Zombie_%d" % data["id"]
			zombie.spawn_seed = data["seed"]
			zombie.position = data["position"]
			zombie.level_manager = level_manager
			zombie.entity_spawner = self
			return zombie
		"structure":
			var structure := (load(data["scene"]) as PackedScene).instantiate() as Structure
			structure.name = "Structure_%d" % data["id"]
			structure.position = data["position"]
			structure.rotation.y = data["yaw"]
			structure.entity_spawner = self
			return structure
	return null
