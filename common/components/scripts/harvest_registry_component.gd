class_name HarvestRegistryComponent extends Node
## Keeps track of which trees are damaged or cut down. Server and singleplayer
## decide; clients are told and ask for the full list once when they join. Trees
## only exist near each peer's camera, so everything goes by id, not by node.

## Ids per packet when a late joiner asks for the list (4 bytes each).
const STATE_BATCH: int = 250

@export var terrain: Terrain
@export var tree_data: HarvestData
## Seconds a cut tree takes to hit the ground. Then the drops appear.
@export var fall_time: float = 1.5

# Server and singleplayer only.
var _damage: Dictionary[Vector3i, int] = {}
# Every peer.
var _harvested: Dictionary[Vector3i, bool] = {}

func _ready() -> void:
	if !terrain or !tree_data:
		push_error("harvest registry component is missing a reference")

static func find_in(node: Node) -> HarvestRegistryComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HarvestRegistryComponent:
			return child as HarvestRegistryComponent
	return null

func get_data(_id: Vector3i) -> HarvestData:
	return tree_data

## Every peer. Horizontal distance from a position to the middle of the trunk,
## INF if there is no such tree.
func get_distance(id: Vector3i, from: Vector3) -> float:
	if !terrain.has_tree(id):
		return INF
	var base := terrain.get_tree_transform(id).origin
	return Vector2(base.x - from.x, base.z - from.z).length()

## Every peer, only effects. strong means it was hit with the right tool.
func show_hit(id: Vector3i, point: Vector3, strong: bool) -> void:
	var effects := HarvestEffectsComponent.find_in(terrain.get_tree_node(id))
	if effects:
		effects.play_hit(point, strong)

## Server and singleplayer. Returns true if the hit counted. hitter_id already
## showed the hit itself.
func apply_hit(id: Vector3i, tool: ToolData, hitter_id: int, from: Vector3, point: Vector3, spawner: EntitySpawner) -> bool:
	if !terrain.has_tree(id):
		return false
	if _harvested.has(id):
		# The hitter still sees this tree, so it missed the message.
		if NetworkHandler.using_multiplayer and hitter_id != multiplayer.get_unique_id():
			_receive_state.rpc_id(hitter_id, PackedInt32Array([_pack_id(id)]))
		return false

	var size := terrain.get_tree_size(id)
	_damage[id] = _damage.get(id, 0) + tree_data.get_damage(tool)
	if _damage[id] >= tree_data.get_health(size):
		_harvest(id, from, size, spawner)
		return true
	if NetworkHandler.using_multiplayer:
		var strong := tree_data.is_best_tool(tool)
		for peer_id: int in multiplayer.get_peers():
			if peer_id != hitter_id:
				_show_hit.rpc_id(peer_id, id, point, strong)
		if hitter_id != multiplayer.get_unique_id():
			show_hit(id, point, strong)
	return true

## Client. Asks the server which trees are already gone.
func request_state() -> void:
	_request_state.rpc_id(1)

# Server and singleplayer.
func _harvest(id: Vector3i, from: Vector3, size: float, spawner: EntitySpawner) -> void:
	_damage.erase(id)
	var base := terrain.get_tree_transform(id).origin
	# Away from whoever cut it.
	var angle := atan2(base.x - from.x, base.z - from.z)
	if NetworkHandler.using_multiplayer:
		_show_harvested.rpc(id, angle)
	_fell(id, angle)

	await get_tree().create_timer(fall_time, false).timeout
	if is_instance_valid(spawner):
		_spawn_drops(base, angle, tree_data.get_drop_count(size), spawner)

# Server and singleplayer. Spreads the drops along the fallen trunk.
func _spawn_drops(base: Vector3, angle: float, count: int, spawner: EntitySpawner) -> void:
	if !tree_data.drop_item:
		return
	var along := Vector3(sin(angle), 0.0, cos(angle))
	for i: int in count:
		var position := base + along * (2.0 + 1.6 * i)
		position.y = terrain.get_ground_height(position) + 0.8
		spawner.spawn_dropped_item(tree_data.drop_item.world_scene_path, position, Vector3.UP * 1.5, 1)

# Every peer. Marks the tree as gone and topples it if it exists here.
func _fell(id: Vector3i, angle: float) -> void:
	if _harvested.has(id):
		return
	_harvested[id] = true
	var base := terrain.get_tree_transform(id)
	var tree := terrain.remove_tree(id)
	var effects := HarvestEffectsComponent.find_in(tree)
	if !effects:
		if tree:
			tree.queue_free()
		return
	# Lie along the ground, also on a slope.
	var length := base.basis.get_scale().y
	var tip := base.origin + Vector3(sin(angle), 0.0, cos(angle)) * length
	tip.y = terrain.get_ground_height(tip) + length * 0.12
	effects.play_fall(tip - base.origin, fall_time)

func _pack_id(id: Vector3i) -> int:
	return id.x << 20 | id.y << 10 | id.z

func _unpack_id(packed: int) -> Vector3i:
	return Vector3i(packed >> 20, packed >> 10 & 0x3FF, packed & 0x3FF)

# Clients. Lost packets only skip a shake.
@rpc("authority", "call_remote", "unreliable")
func _show_hit(id: Vector3i, point: Vector3, strong: bool) -> void:
	show_hit(id, point, strong)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _show_harvested(id: Vector3i, angle: float) -> void:
	if terrain.has_tree(id):
		_fell(id, angle)

# Server.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server():
		return
	var packed := PackedInt32Array()
	for id: Vector3i in _harvested:
		packed.append(_pack_id(id))
	for start: int in range(0, packed.size(), STATE_BATCH):
		_receive_state.rpc_id(multiplayer.get_remote_sender_id(), packed.slice(start, start + STATE_BATCH))

# Clients. Trees that were cut earlier just turn into stumps.
@rpc("authority", "call_remote", "reliable")
func _receive_state(packed: PackedInt32Array) -> void:
	for value: int in packed:
		var id := _unpack_id(value)
		if _harvested.has(id) or !terrain.has_tree(id):
			continue
		_harvested[id] = true
		var tree := terrain.remove_tree(id)
		if tree:
			tree.queue_free()
