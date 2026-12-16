class_name EntitySpawner extends MultiplayerSpawner
## Spawns players and dropped items into EntityRoot. The server decides every
## spawn and despawn; spawn_function runs on all peers. Gives each player its
## level_manager and entity_spawner references before it enters the tree.

@export var network_player : PackedScene
@export var main_game : MainGame
@export var level_manager : LevelManager

var _next_item_id: int = 0
var removed_level_items: Array[NodePath] = []

func _ready() -> void:
	if !main_game:
		push_error("main game not found in multiplayer spawner")
	spawn_function = _spawn_entity
	multiplayer.peer_connected.connect(spawn_player)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if level_manager:
		level_manager.level_unloading.connect(_on_level_unloading)
	else:
		push_error("level manager not found in multiplayer spawner")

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

## The node spawned entities are added to (EntityRoot).
func get_entity_root() -> Node:
	return get_node_or_null(spawn_path)

func spawn_dropped_item(scene_path: String, pos: Vector3, vel: Vector3, qty: int) -> Node:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return null
	_next_item_id += 1
	return spawn({
		"type": "item",
		"name": "Item_%d" % _next_item_id,
		"scene": scene_path,
		"pos": pos,
		"vel": vel,
		"qty": qty,
	})

func _spawn_entity(data: Dictionary) -> Node:
	match data.get("type", ""):
		"player":
			var player := network_player.instantiate() as Player
			player.name = str(data["id"])
			player.level_manager = level_manager
			player.entity_spawner = self
			return player
		"item":
			var scene := load(data["scene"]) as PackedScene
			if !scene:
				push_error("MultiplayerSpawner failed to load item scene: ", data["scene"])
				return null

			var dropped := scene.instantiate() as Node3D
			dropped.name = data["name"]

			var interaction_comp := InteractionComponent.find_in(dropped)
			if interaction_comp:
				interaction_comp.quantity = data["qty"]

			dropped.position = data["pos"]
			debug_drop("spawn_function built %s qty %d at %s" % [data["name"], data["qty"], data["pos"]])  # DEBUG_DROPS
			_trace_item(dropped)  # DEBUG_DROPS
			if dropped is RigidBody3D:
				if NetworkHandler.using_multiplayer and !multiplayer.is_server():
					# Let the server simulate physics; clients follow MultiplayerSynchronizer
					dropped.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
					dropped.freeze = true
				else:
					dropped.linear_velocity = data["vel"]
			return dropped
	return null

func remove_world_item(item: Node) -> void:
	# Spawned items (in EntityRoot) despawn on clients automatically.
	# Level-placed items don't, so tell clients and remember for late joiners.
	debug_drop("remove_world_item %s at %s" % [item.name, (item as Node3D).global_position if item is Node3D else Vector3.ZERO])  # DEBUG_DROPS
	if NetworkHandler.using_multiplayer and item.get_parent() != get_node(spawn_path):
		var path := item.get_path()
		removed_level_items.append(path)
		_remove_level_item.rpc(path)
	item.queue_free()

@rpc("any_peer", "call_remote", "reliable")
func request_removed_items() -> void:
	if !multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	for path in removed_level_items:
		_remove_level_item.rpc_id(sender_id, path)

@rpc("authority", "call_remote", "reliable")
func _remove_level_item(path: NodePath) -> void:
	var item := get_node_or_null(path)
	if item:
		item.queue_free()

# Removed paths belong to the level that is being freed. A reloaded level reuses
# the same node paths, so stale entries would delete fresh items for late joiners.
func _on_level_unloading() -> void:
	removed_level_items.clear()

# --- Temporary drop tracing. Remove every line marked DEBUG_DROPS when #13 is done. ---  # DEBUG_DROPS
  # DEBUG_DROPS
## Prints a drop trace line tagged with this peer's id.  # DEBUG_DROPS
func debug_drop(message: String) -> void:  # DEBUG_DROPS
	var peer_id := multiplayer.get_unique_id() if NetworkHandler.using_multiplayer else 1  # DEBUG_DROPS
	print("[drop peer %d t=%.2f] %s" % [peer_id, Time.get_ticks_msec() / 1000.0, message])  # DEBUG_DROPS
  # DEBUG_DROPS
func _trace_item(item: Node3D) -> void:  # DEBUG_DROPS
	item.tree_exiting.connect(func() -> void: debug_drop("%s leaving tree at %s" % [item.name, item.global_position]))  # DEBUG_DROPS
	item.ready.connect(func() -> void:  # DEBUG_DROPS
		debug_drop("%s in tree at %s, frozen %s" % [item.name, item.global_position, (item as RigidBody3D).freeze if item is RigidBody3D else false])  # DEBUG_DROPS
		var item_ref : WeakRef = weakref(item)  # DEBUG_DROPS
		for delay: float in [0.5, 3.0]:  # DEBUG_DROPS
			get_tree().create_timer(delay).timeout.connect(func() -> void:  # DEBUG_DROPS
				var live := item_ref.get_ref() as Node3D  # DEBUG_DROPS
				if live:  # DEBUG_DROPS
					debug_drop("%s after %.1fs at %s, visible %s" % [live.name, delay, live.global_position, live.is_visible_in_tree()])  # DEBUG_DROPS
			)  # DEBUG_DROPS
	, CONNECT_ONE_SHOT)  # DEBUG_DROPS
