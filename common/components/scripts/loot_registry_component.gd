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
	return ComponentFinder.find(node, LootRegistryComponent) as LootRegistryComponent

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
## Returns false if it was open already. luck is the opener's, 0 is none.
func open(id: int, opener_id: int, spawner: EntitySpawner, luck: float = 0.0) -> bool:
	if !field.has_container(id):
		return false
	if _opened.has(id):
		# The opener still sees it closed, so it missed the message.
		if NetworkHandler.using_multiplayer and opener_id != multiplayer.get_unique_id():
			_receive_state.rpc_id(opener_id, PackedInt32Array([id]))
		return false
	var items := field.get_data(id).roll_items(luck)
	var piles := _make_piles(items, field.get_data(id).pile_size)
	_mark_open(id, true, piles.size())
	for peer_id: int in NetworkHandler.world_peers:
		_show_open.rpc_id(peer_id, id, piles.size())
	_drop_loot(id, piles, spawner)
	return true

## Client. Asks the server which containers are already open.
func request_state() -> void:
	_request_state.rpc_id(1)

# Server and singleplayer. The same items together, up to pile_size, so a lot of
# loot isn't a lot of synced items.
func _make_piles(items: Array[ItemData], pile_size: int) -> Array[InventorySlot]:
	var piles: Array[InventorySlot] = []
	for item: ItemData in items:
		var pile: InventorySlot = null
		for other: InventorySlot in piles:
			if other.item_data == item and other.quantity < mini(pile_size, item.stack_size):
				pile = other
				break
		if !pile:
			pile = InventorySlot.new()
			pile.item_data = item
			pile.quantity = 0
			piles.append(pile)
		pile.quantity += 1
	return piles

# Server and singleplayer. The piles hop out of the top, spread in a ring.
func _drop_loot(id: int, piles: Array[InventorySlot], spawner: EntitySpawner) -> void:
	if !is_instance_valid(spawner):
		return
	var base := field.get_container_transform(id).origin
	var start := randf() * TAU
	for i: int in piles.size():
		var turn := start + TAU * i / piles.size()
		var outwards := Vector3(sin(turn), 0.0, cos(turn))
		spawner.spawn_dropped_item(piles[i].item_data.world_scene_path,
			base + outwards * 0.4 + Vector3.UP * 1.7, outwards * 1.6 + Vector3.UP * 2.5, piles[i].quantity)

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
