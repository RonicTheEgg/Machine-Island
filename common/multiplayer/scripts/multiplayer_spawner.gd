class_name EntitySpawner extends MultiplayerSpawner
## Spawns players into EntityRoot. The server decides every spawn and despawn;
## spawn_function runs on all peers. Gives each player its level_manager and
## entity_spawner references before it enters the tree. Items go through ItemSync.

@export var network_player : PackedScene
@export var main_game : MainGame
@export var level_manager : LevelManager
@export var item_sync : ItemSync

func _ready() -> void:
	if !main_game:
		push_error("main game not found in multiplayer spawner")
	spawn_function = _spawn_entity
	multiplayer.peer_connected.connect(spawn_player)
	Events.host_play_requested.connect(_on_host_play_requested)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if !level_manager or !item_sync:
		push_error("level manager or item sync not found in multiplayer spawner")

func _on_peer_disconnected(id: int) -> void:
	if !multiplayer.is_server():
		return
	var player := get_node(spawn_path).get_node_or_null(str(id))
	if player:
		player.queue_free()

func spawn_player(id : int) -> void:
	if !multiplayer.is_server():
		return
	var player := spawn({"type": "player", "id": id}) as Player
	if player:
		level_manager.place_player_at_level_spawn.call_deferred(player)

# peer_connected only fires for remote peers, so the host spawns its own player.
func _on_host_play_requested() -> void:
	var id := multiplayer.get_unique_id()
	if !get_entity_root().has_node(str(id)):
		spawn_player(id)

## The node spawned entities are added to (EntityRoot).
func get_entity_root() -> Node:
	return get_node_or_null(spawn_path)

## Server and singleplayer. Puts an item into the world. Returns null on failure.
func spawn_dropped_item(scene_path: String, pos: Vector3, vel: Vector3, qty: int, durability: int = -1) -> Node:
	return item_sync.spawn_item(scene_path, pos, vel, qty, durability)

## Server and singleplayer. Takes an item out of the world.
func remove_world_item(item: Node) -> void:
	item_sync.remove_item(item)

func _spawn_entity(data: Dictionary) -> Node:
	match data.get("type", ""):
		"player":
			var player := network_player.instantiate() as Player
			player.name = str(data["id"])
			player.level_manager = level_manager
			player.entity_spawner = self
			return player
	return null
