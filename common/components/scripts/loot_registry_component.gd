class_name LootRegistryComponent extends Node
## Keeps track of which loot containers are open. Server and singleplayer decide
## and drop the loot; clients are told and ask for the full list once when they
## join. Containers only exist near each peer's camera, so everything goes by id.

@export var field: LootFieldComponent

# Every peer.
var _opened: Dictionary[int, bool] = {}

func _ready() -> void:
	if !field:
		push_error("loot registry component is missing a reference")
		return
	field.container_built.connect(_on_container_built)

static func find_in(node: Node) -> LootRegistryComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is LootRegistryComponent:
			return child as LootRegistryComponent
	return null

## Every peer. What kind of container this is, or null if the id does not exist.
func get_data(id: int) -> LootData:
	return field.get_data(id) if field.has_container(id) else null

## Every peer. Horizontal distance from a position to the container, INF if there
## is none with this id.
func get_distance(id: int, from: Vector3) -> float:
	if !field.has_container(id):
		return INF
	var base := field.get_container_transform(id).origin
	return Vector2(base.x - from.x, base.z - from.z).length()

## Server and singleplayer. Opens a container once and drops what is in it.
## Returns false if it was open already.
func open(id: int, opener_id: int, spawner: EntitySpawner) -> bool:
	if !field.has_container(id):
		return false
	if _opened.has(id):
		# The opener still sees it closed, so it missed the message.
		if NetworkHandler.using_multiplayer and opener_id != multiplayer.get_unique_id():
			_receive_state.rpc_id(opener_id, PackedInt32Array([id]))
		return false
	var items := field.get_data(id).roll_items()
	_mark_open(id, true, items.size())
	if NetworkHandler.using_multiplayer:
		_show_open.rpc(id, items.size())
	_drop_loot(id, items, spawner)
	return true

## Client. Asks the server which containers are already open.
func request_state() -> void:
	_request_state.rpc_id(1)

# Server and singleplayer. The items hop out of the top, spread in a ring.
func _drop_loot(id: int, items: Array[ItemData], spawner: EntitySpawner) -> void:
	if !is_instance_valid(spawner):
		return
	var base := field.get_container_transform(id).origin
	var start := randf() * TAU
	for i: int in items.size():
		var turn := start + TAU * i / items.size()
		var outwards := Vector3(sin(turn), 0.0, cos(turn))
		spawner.spawn_dropped_item(items[i].world_scene_path,
			base + outwards * 0.4 + Vector3.UP * 1.7, outwards * 1.6 + Vector3.UP * 2.5, 1)

# Every peer.
func _mark_open(id: int, animate: bool, pops: int = 0) -> void:
	if _opened.has(id):
		return
	_opened[id] = true
	var lootable := field.get_lootable(id)
	if lootable:
		lootable.show_open(animate, pops)

# Every peer. An open container can stream out and back in.
func _on_container_built(id: int, lootable: LootableComponent) -> void:
	if _opened.has(id):
		lootable.show_open(false)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _show_open(id: int, pops: int) -> void:
	_mark_open(id, true, pops)

# Server.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server() or _opened.is_empty():
		return
	_receive_state.rpc_id(multiplayer.get_remote_sender_id(), PackedInt32Array(_opened.keys()))

# Clients. Containers that were opened earlier.
@rpc("authority", "call_remote", "reliable")
func _receive_state(ids: PackedInt32Array) -> void:
	for id: int in ids:
		_mark_open(id, false)
