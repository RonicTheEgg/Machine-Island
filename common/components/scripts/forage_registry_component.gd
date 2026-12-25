class_name ForageRegistryComponent extends Node
## Keeps track of which wild plants are picked and when they are ripe again.
## Server and singleplayer decide; clients are told about every picked plant and
## ask for the full list once when they join. Growing back follows the level's
## clock, which every peer has, so it needs no message. Everything goes by id,
## because plants only exist near each peer's camera.

const CHECK_INTERVAL: float = 0.5

@export var field: ForageFieldComponent
@export var clock: DayNightComponent

# Every peer. When a plant is ripe again, on the clock. INF is never.
var _picked: Dictionary[int, float] = {}
var _check_left: float = CHECK_INTERVAL

func _ready() -> void:
	if !field or !clock:
		push_error("forage registry component is missing a reference")
		set_process(false)
		return
	field.plant_built.connect(_on_plant_built)

func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_INTERVAL
	for id: int in _picked.keys():
		if _picked[id] <= clock.get_time():
			_picked.erase(id)
			_show(id, true, true)

static func find_in(node: Node) -> ForageRegistryComponent:
	return ComponentFinder.find(node, ForageRegistryComponent) as ForageRegistryComponent

## Every peer.
func is_ripe(id: int) -> bool:
	return field.has_plant(id) and !_picked.has(id)

## Every peer. Horizontal distance from a position to the plant, INF if there is
## none with this id.
func get_distance(id: int, from: Vector3) -> float:
	if !field.has_plant(id):
		return INF
	var base := field.get_plant_transform(id).origin
	return Vector2(base.x - from.x, base.z - from.z).length()

## Server and singleplayer. Marks a plant as picked, for everyone. Returns false
## if it isn't ripe.
func pick(id: int, picker_id: int) -> bool:
	if !field.has_plant(id):
		return false
	if _picked.has(id):
		# The picker still sees it ripe, so it missed the message.
		if NetworkHandler.using_multiplayer and picker_id != multiplayer.get_unique_id():
			_receive_state.rpc_id(picker_id, PackedInt32Array([id]), PackedFloat32Array([_picked[id]]))
		return false
	var days := field.get_data(id).regrow_days
	var ripe_at := INF
	if days > 0.0:
		ripe_at = clock.get_time() + days * (clock.day_length + clock.night_length)
	_mark_picked(id, ripe_at, true)
	for peer_id: int in NetworkHandler.world_peers:
		_show_picked.rpc_id(peer_id, id, ripe_at)
	return true

## Client. Asks the server which plants are already picked.
func request_state() -> void:
	_request_state.rpc_id(1)

# Every peer.
func _mark_picked(id: int, ripe_at: float, animate: bool) -> void:
	_picked[id] = ripe_at
	_show(id, false, animate)

func _show(id: int, ripe: bool, animate: bool) -> void:
	var plant := field.get_forageable(id)
	if plant:
		plant.show_ripe(ripe, animate)

# Every peer. A picked plant can stream out and back in.
func _on_plant_built(id: int, forageable: ForageableComponent) -> void:
	if _picked.has(id):
		forageable.show_ripe(false, false)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _show_picked(id: int, ripe_at: float) -> void:
	_mark_picked(id, ripe_at, true)

# Server.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server() or _picked.is_empty():
		return
	_receive_state.rpc_id(multiplayer.get_remote_sender_id(),
		PackedInt32Array(_picked.keys()), PackedFloat32Array(_picked.values()))

# Clients. Plants that were picked earlier.
@rpc("authority", "call_remote", "reliable")
func _receive_state(ids: PackedInt32Array, ripe_at: PackedFloat32Array) -> void:
	for i: int in mini(ids.size(), ripe_at.size()):
		_mark_picked(ids[i], ripe_at[i], false)
