class_name RideComponent extends Node
## Lets a player sit on a raft and paddle it. RaftSeatsComponent decides who sits where.
## Owning peer: asks to board and leave, and sends the keys when they change.
## Server: checks the requests and holds what the player paddles.
## Every peer: holds the player on its spot, every frame, from the raft as this peer
## draws it. So nothing about the rider's place has to be sent.

## A held key is sent again this often, in seconds.
const _REPEAT_TIME: float = 1.0
## The server lets go of a key it hasn't heard about for this long, in seconds, so
## a lost packet can't keep it pressed.
const _FORGET_TIME: float = 3.0
## Clear space between the hull and a player who gets off, in metres.
const _EXIT_MARGIN: float = 1.2

@export var parent: Player
@export var inventory: InventoryComponent
@export var smoothing: VisualSmoothingComponent
@export var raycast: RayCast3D
## Has to be in the hand to paddle at full strength.
@export var paddle: ItemData
## What bare hands do, as a part of a paddle.
@export_range(0.0, 1.0, 0.05) var hand_strength: float = 0.3
## Distance from the middle of the raft the server accepts, from the player's feet.
@export_range(1.0, 30.0, 0.5, "suffix:m") var server_reach: float = 11.0
## How long the prompt to leave stays after boarding, in seconds.
@export_range(0.0, 30.0, 0.5, "suffix:s") var hint_time: float = 4.0

# Every peer. The raft it sits on and the number of the spot.
var _seats: RaftSeatsComponent = null
var _index: int = -1
# Owning peer.
var _raft_yaw: float = 0.0
var _hint_left: float = 0.0
var _keys: Vector2i = Vector2i.ZERO
var _repeat_left: float = 0.0
var _cached_collider: Object = null
var _cached_target: RaftSeatsComponent = null
# Server. What the player holds: x turns left, y goes forward.
var _held: Vector2i = Vector2i.ZERO
var _held_left: float = 0.0

func _ready() -> void:
	# After VisualSmoothingComponent, like CarriedFollowComponent.
	process_priority = 10
	if !parent or !inventory or !smoothing or !raycast or !paddle:
		push_error("ride component is missing a reference")
		set_process(false)

func _process(delta: float) -> void:
	_held_left -= delta
	if _held_left <= 0.0:
		_held = Vector2i.ZERO
	if !parent.is_riding or !is_instance_valid(_seats):
		return
	if parent.is_local:
		_hint_left -= delta
		_turn_along()
		_read_keys(delta)
	parent.global_position = _seats.get_seat_position(_index)
	parent.velocity = Vector3.ZERO
	smoothing.snap_position()

static func find_in(node: Node) -> RideComponent:
	return ComponentFinder.find(node, RideComponent) as RideComponent

## Local player. The raft looked at that can be boarded, or null. A full one too.
func get_target() -> RaftSeatsComponent:
	if parent.is_riding or parent.is_placing or !parent.has_free_hands():
		return null
	var collider := raycast.get_collider()
	# find_in() is a recursive search, so only run it for a new collider.
	if collider != _cached_collider:
		_cached_collider = collider
		_cached_target = RaftSeatsComponent.find_in(collider as Structure)
	return _cached_target if is_instance_valid(_cached_target) else null

## Local player. For the raft looked at.
func get_prompt() -> String:
	var target := get_target()
	if target == null:
		return ""
	if target.is_full():
		return "The raft is full"
	return "Board the raft (%d/%d)" % [target.get_rider_count(), target.seats.size()]

## Local player. It just boarded.
func is_new() -> bool:
	return parent.is_riding and _hint_left > 0.0

## Owning peer.
func request_board() -> void:
	var target := get_target()
	if target == null or target.is_full():
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_board.rpc_id(1, target.parent.get_path())
	else:
		_board(target.parent)

## Owning peer.
func request_leave() -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_leave.rpc_id(1)
	else:
		force_off()

## Server and singleplayer. Takes the player off its raft, if it is on one.
func force_off() -> void:
	if is_instance_valid(_seats):
		_seats.leave(self)

## Owning peer. It is on a raft and holds a paddling key.
func is_holding_keys() -> bool:
	return parent.is_riding and _keys != Vector2i.ZERO

## Server and singleplayer. x turns left, y goes forward, 1 is one paddle.
func get_push() -> Vector2:
	return Vector2(_held) * (1.0 if inventory.get_selected_item() == paddle else hand_strength)

## Every peer. RaftSeatsComponent calls it.
func sit(seats: RaftSeatsComponent, index: int) -> void:
	_seats = seats
	_index = index
	_held = Vector2i.ZERO
	parent.is_riding = true
	parent.velocity = Vector3.ZERO
	if !parent.is_local:
		return
	_raft_yaw = seats.parent.global_rotation.y
	_hint_left = hint_time
	_keys = Vector2i.ZERO
	# So a rider looks and hits past its own raft.
	raycast.add_exception(seats.parent)

## Every peer. RaftSeatsComponent calls it. The owner puts itself next to the raft,
## unless the raft is gone.
func get_off(moves: bool) -> void:
	var raft: Structure = _seats.parent if is_instance_valid(_seats) else null
	_seats = null
	_index = -1
	_held = Vector2i.ZERO
	parent.is_riding = false
	parent.velocity = Vector3.ZERO
	if !parent.is_local or raft == null:
		return
	raycast.remove_exception(raft)
	if moves:
		parent.global_position = _find_exit(raft)
		parent.reset_physics_interpolation()

# --- Owning peer ---

# The view turns with the raft.
func _turn_along() -> void:
	var yaw := _seats.parent.global_rotation.y
	parent.rotation.y += wrapf(yaw - _raft_yaw, -PI, PI)
	_raft_yaw = yaw

func _read_keys(delta: float) -> void:
	var keys := Vector2i.ZERO
	if !parent.is_inventory_open and !parent.is_typing and !parent.is_dead and !parent.is_knocked:
		keys.x = roundi(Input.get_axis("move_right", "move_left"))
		keys.y = roundi(Input.get_axis("move_backward", "move_forward"))
	_repeat_left -= delta
	if keys == _keys and (keys == Vector2i.ZERO or _repeat_left > 0.0):
		return
	_keys = keys
	_repeat_left = _REPEAT_TIME
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_send_keys.rpc_id(1, keys)
	else:
		_hold(keys)

# Over the edge the player looks at, else over another one. On land it stands on the
# ground, else it drops into the water.
func _find_exit(raft: Structure) -> Vector3:
	var hull := raft.data.hull + Vector2.ONE * _EXIT_MARGIN
	var look := raft.global_basis.inverse() * parent.global_basis.z
	var angle := atan2(look.x, look.z)
	var first := Vector3.INF
	for turn: float in [0.0, 0.5, -0.5, 1.0]:
		var side := Vector2(sin(angle + turn * PI), cos(angle + turn * PI))
		# From the middle to the edge of the rectangle around the hull.
		side *= minf(hull.x / maxf(absf(side.x), 0.001), hull.y / maxf(absf(side.y), 0.001))
		var at := raft.global_transform * Vector3(side.x, 0.0, side.y)
		var water := WaterComponent.find_for(self)
		if water:
			at.y = maxf(at.y, water.get_surface() - water.get_water_depth(at) + 0.1)
		if !first.is_finite():
			first = at
		if _is_free(at, raft):
			return at
	return first

func _is_free(at: Vector3, raft: Structure) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.7
	shape.height = 3.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.9)
	query.collision_mask = 1
	query.exclude = [parent.get_rid(), raft.get_rid()]
	return parent.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

# --- Server and singleplayer ---

func _board(raft: Structure) -> void:
	var seats := RaftSeatsComponent.find_in(raft)
	if seats == null or raft.is_queued_for_deletion() or parent.is_riding or !parent.has_free_hands():
		return
	if parent.global_position.distance_to(raft.global_position) <= server_reach:
		seats.board(self)

func _hold(keys: Vector2i) -> void:
	_held = keys.clampi(-1, 1)
	_held_left = _FORGET_TIME

func _is_from_owner() -> bool:
	return multiplayer.is_server() and multiplayer.get_remote_sender_id() == parent.get_multiplayer_authority()

@rpc("any_peer", "call_remote", "reliable")
func _request_board(path: NodePath) -> void:
	if _is_from_owner():
		_board(get_node_or_null(path) as Structure)

@rpc("any_peer", "call_remote", "reliable")
func _request_leave() -> void:
	if _is_from_owner():
		force_off()

@rpc("any_peer", "call_remote", "reliable")
func _send_keys(keys: Vector2i) -> void:
	if _is_from_owner() and parent.is_riding:
		_hold(keys)
