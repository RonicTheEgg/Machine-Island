class_name HarvestRegistryComponent extends Node
## Keeps track of which trees and rocks are damaged or gone. Server and
## singleplayer decide; clients are told and ask for the full list once when they
## join. They only exist near each peer's camera, so everything goes by id, not
## by node.

## Ids per packet when a late joiner asks for the list (4 bytes each).
const STATE_BATCH: int = 250

@export var terrain: Terrain
@export var tree_data: HarvestData
@export var rock_field: RockFieldComponent
@export var rock_data: HarvestData
## Seconds a cut tree takes to hit the ground. Then the drops appear.
@export var fall_time: float = 1.5

# Server and singleplayer. Clients only have what they were told, for rocks.
var _damage: Dictionary[Vector3i, int] = {}
# Every peer.
var _harvested: Dictionary[Vector3i, bool] = {}

func _ready() -> void:
	if !terrain or !tree_data or !rock_field or !rock_data:
		push_error("harvest registry component is missing a reference")
		return
	rock_field.rock_built.connect(_on_rock_built)

static func find_in(node: Node) -> HarvestRegistryComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HarvestRegistryComponent:
			return child as HarvestRegistryComponent
	return null

func get_data(id: Vector3i) -> HarvestData:
	return rock_data if RockFieldComponent.is_rock_id(id) else tree_data

## Every peer. Horizontal distance from a position to the middle of the tree or
## rock, INF if there is none with this id.
func get_distance(id: Vector3i, from: Vector3) -> float:
	if !_exists(id):
		return INF
	var base := _get_base(id)
	return Vector2(base.x - from.x, base.z - from.z).length()

## Every peer, only effects. strong means it was hit with the right tool.
func show_hit(id: Vector3i, point: Vector3, strong: bool) -> void:
	var effects := HarvestEffectsComponent.find_in(_get_node_for(id))
	if effects:
		effects.play_hit(point, strong)

## Server and singleplayer. Returns true if the hit counted. hitter_id already
## showed the hit itself.
func apply_hit(id: Vector3i, tool: ToolData, hitter_id: int, from: Vector3, point: Vector3, spawner: EntitySpawner) -> bool:
	if !_exists(id):
		return false
	if _harvested.has(id):
		# The hitter still sees it, so it missed the message.
		if NetworkHandler.using_multiplayer and hitter_id != multiplayer.get_unique_id():
			_receive_state.rpc_id(hitter_id, PackedInt32Array([_pack_id(id)]))
		return false

	var data := get_data(id)
	var damage := data.get_damage(tool)
	if damage > 0:
		var size := _get_size(id)
		_damage[id] = _damage.get(id, 0) + damage
		if _damage[id] >= data.get_health(size):
			_harvest(id, from, size, spawner)
			return true
		_share_damage(id)
	if NetworkHandler.using_multiplayer:
		var strong := data.is_best_tool(tool)
		for peer_id: int in multiplayer.get_peers():
			if peer_id != hitter_id:
				_show_hit.rpc_id(peer_id, id, point, strong)
		if hitter_id != multiplayer.get_unique_id():
			show_hit(id, point, strong)
	return damage > 0

## Client. Asks the server which trees and rocks are already gone.
func request_state() -> void:
	_request_state.rpc_id(1)

# Server and singleplayer.
func _harvest(id: Vector3i, from: Vector3, size: float, spawner: EntitySpawner) -> void:
	var base := _get_base(id)
	# Away from whoever cut it.
	var angle := atan2(base.x - from.x, base.z - from.z)
	if NetworkHandler.using_multiplayer:
		_show_harvested.rpc(id, angle)
	if RockFieldComponent.is_rock_id(id):
		_break_rock(id)
		_spawn_rock_drops(base, angle, rock_data.get_drop_count(size), spawner)
		return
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

# Server and singleplayer. Spreads the drops in a ring where the rock was.
func _spawn_rock_drops(base: Vector3, angle: float, count: int, spawner: EntitySpawner) -> void:
	if !rock_data.drop_item or !is_instance_valid(spawner):
		return
	for i: int in count:
		var turn := angle + TAU * i / count
		var outwards := Vector3(sin(turn), 0.0, cos(turn))
		var position := base + outwards * 0.7
		position.y = terrain.get_ground_height(position) + 0.7
		spawner.spawn_dropped_item(rock_data.drop_item.world_scene_path, position, outwards * 0.8 + Vector3.UP * 2.0, 1)

# Server and singleplayer. Tells everyone how far along a rock is. Damage only
# goes up and every message has the total, so a lost one is fixed by the next.
func _share_damage(id: Vector3i) -> void:
	if !RockFieldComponent.is_rock_id(id):
		return
	_show_rock_damage(id, true)
	if NetworkHandler.using_multiplayer:
		_receive_damage.rpc(id, _damage[id])

# Every peer.
func _show_rock_damage(id: Vector3i, animate: bool) -> void:
	var shrink := DamageShrinkComponent.find_in(rock_field.get_rock_node(id))
	if shrink:
		shrink.show_damage(_damage.get(id, 0) / float(rock_data.get_health(_get_size(id))), animate)

# Every peer. A half-mined rock can stream out and back in.
func _on_rock_built(id: Vector3i, _rock: Node3D) -> void:
	if _damage.has(id):
		_show_rock_damage(id, false)

# Every peer. Marks the rock as gone and bursts it if it exists here.
func _break_rock(id: Vector3i) -> void:
	if _harvested.has(id):
		return
	_mark_harvested(id)
	var rock := rock_field.remove_rock(id)
	var effects := HarvestEffectsComponent.find_in(rock)
	if effects:
		effects.play_break()
	elif rock:
		rock.queue_free()

func _mark_harvested(id: Vector3i) -> void:
	_harvested[id] = true
	_damage.erase(id)

func _exists(id: Vector3i) -> bool:
	return rock_field.has_rock(id) if RockFieldComponent.is_rock_id(id) else terrain.has_tree(id)

func _get_base(id: Vector3i) -> Vector3:
	if RockFieldComponent.is_rock_id(id):
		return rock_field.get_rock_transform(id).origin
	return terrain.get_tree_transform(id).origin

func _get_size(id: Vector3i) -> float:
	return rock_field.get_rock_size(id) if RockFieldComponent.is_rock_id(id) else terrain.get_tree_size(id)

func _get_node_for(id: Vector3i) -> Node3D:
	return rock_field.get_rock_node(id) if RockFieldComponent.is_rock_id(id) else terrain.get_tree_node(id)

# Every peer. Marks the tree as gone and topples it if it exists here.
func _fell(id: Vector3i, angle: float) -> void:
	if _harvested.has(id):
		return
	_mark_harvested(id)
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

# Clients. total is all the damage so far, so late or lost packets do no harm.
@rpc("authority", "call_remote", "unreliable")
func _receive_damage(id: Vector3i, total: int) -> void:
	if !RockFieldComponent.is_rock_id(id) or !_exists(id) or _harvested.has(id):
		return
	_damage[id] = maxi(_damage.get(id, 0), total)
	_show_rock_damage(id, true)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _show_harvested(id: Vector3i, angle: float) -> void:
	if !_exists(id):
		return
	if RockFieldComponent.is_rock_id(id):
		_break_rock(id)
	else:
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

# Clients. Trees that were cut earlier just turn into stumps, rocks disappear.
@rpc("authority", "call_remote", "reliable")
func _receive_state(packed: PackedInt32Array) -> void:
	for value: int in packed:
		var id := _unpack_id(value)
		if _harvested.has(id) or !_exists(id):
			continue
		_mark_harvested(id)
		var standing := rock_field.remove_rock(id) if RockFieldComponent.is_rock_id(id) else terrain.remove_tree(id)
		if standing:
			standing.queue_free()
