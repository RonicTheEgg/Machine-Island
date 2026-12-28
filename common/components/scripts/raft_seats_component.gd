class_name RaftSeatsComponent extends Node
## Holds who sits on which spot of a raft. Server: gives the spots out and takes
## them back from players who are knocked, dead or gone. Every peer: hears every
## change and tells the riders' RideComponents, which do the rest. Late joiners
## ask for the spots.

@export var parent: Structure
@export var seats: Array[Marker3D] = []

# Every peer. Node names of the riders, empty for a free spot.
var _names: PackedStringArray = []
# Every peer. Null for a free spot, or while the rider isn't in the world here yet.
var _riders: Array[RideComponent] = []

func _ready() -> void:
	_names.resize(seats.size())
	_riders.resize(seats.size())
	if !parent or seats.is_empty():
		push_error("raft seats component is missing a reference")
		set_physics_process(false)
		return
	if !_is_server():
		_request_state.rpc_id(1)

func _physics_process(_delta: float) -> void:
	for i: int in seats.size():
		if !_names[i].is_empty() and !is_instance_valid(_riders[i]):
			_seat(i)
	if _is_server():
		_free_lost_seats()

# The raft broke. Whoever was on it falls into the water where it is.
func _exit_tree() -> void:
	for i: int in _riders.size():
		if is_instance_valid(_riders[i]):
			_riders[i].get_off(false)
		_riders[i] = null

static func find_in(node: Node) -> RaftSeatsComponent:
	return ComponentFinder.find(node, RaftSeatsComponent) as RaftSeatsComponent

## Every peer.
func get_seat_position(index: int) -> Vector3:
	return seats[index].global_position

## Every peer.
func get_rider_count() -> int:
	return _names.size() - _names.count("")

## Every peer.
func is_full() -> bool:
	return get_rider_count() == _names.size()

## Server and singleplayer. What all riders paddle together: x turns (left is
## positive), y goes forward. Opposite keys cancel out.
func get_push() -> Vector2:
	var push := Vector2.ZERO
	for i: int in _riders.size():
		if is_instance_valid(_riders[i]):
			push += _riders[i].get_push()
	return push

## Server and singleplayer. Puts a player on the free spot closest to it.
func board(rider: RideComponent) -> bool:
	if _names.has(String(rider.parent.name)):
		return false
	var best := -1
	var best_distance := INF
	for i: int in seats.size():
		var distance := seats[i].global_position.distance_to(rider.parent.global_position)
		if _names[i].is_empty() and distance < best_distance:
			best = i
			best_distance = distance
	if best < 0:
		return false
	var names := _names.duplicate()
	names[best] = String(rider.parent.name)
	_send(names)
	return true

## Server and singleplayer.
func leave(rider: RideComponent) -> void:
	var index := _names.find(String(rider.parent.name))
	if index < 0:
		return
	var names := _names.duplicate()
	names[index] = ""
	_send(names)

func _is_server() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# Server and singleplayer.
func _free_lost_seats() -> void:
	var names := _names.duplicate()
	for i: int in names.size():
		if names[i].is_empty():
			continue
		if !is_instance_valid(_riders[i]) or _riders[i].parent.is_dead or _riders[i].parent.is_knocked:
			names[i] = ""
	if names != _names:
		_send(names)

# Server and singleplayer.
func _send(names: PackedStringArray) -> void:
	_show(names)
	if NetworkHandler.using_multiplayer:
		for peer: int in NetworkHandler.world_peers:
			_receive.rpc_id(peer, names)

# Every peer.
func _show(names: PackedStringArray) -> void:
	if names.size() != seats.size():
		return
	for i: int in names.size():
		if names[i] == _names[i]:
			continue
		if is_instance_valid(_riders[i]):
			_riders[i].get_off(true)
		_riders[i] = null
	_names = names
	for i: int in names.size():
		if !names[i].is_empty() and !is_instance_valid(_riders[i]):
			_seat(i)

# Every peer. The player may not be in the world here yet; it is tried again.
func _seat(index: int) -> void:
	var rider := RideComponent.find_in(parent.get_parent().get_node_or_null(NodePath(_names[index])))
	_riders[index] = rider
	if rider:
		rider.sit(self, index)

# Server. For a peer that just got this raft.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		_receive.rpc_id(multiplayer.get_remote_sender_id(), _names)

# Clients. All spots, so the next change fixes a lost packet.
@rpc("authority", "call_remote", "reliable")
func _receive(names: PackedStringArray) -> void:
	_show(names)
