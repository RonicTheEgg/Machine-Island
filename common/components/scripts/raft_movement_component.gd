class_name RaftMovementComponent extends Node
## Moves a raft over the water. Server: adds up what the riders paddle, keeps it off
## the ground and other obstacles, and sends the result 10 times a second while it
## moves. Clients: move on with the last known speed and ease towards what the
## server says. A raft that lies still costs nearly nothing.

## Further off than this it jumps to where the server has it, in metres.
const _SNAP_DISTANCE: float = 5.0
## Clients move on by themselves for at most this long without news, in seconds.
const _MAX_GUESS_TIME: float = 0.4
## How often a raft with someone on it repeats where it is while it lies still, in
## seconds, in case the relay dropped the last packet.
const _REPEAT_TIME: float = 2.0
## Slower than this it stops, in m/s and radians/s.
const _STOP_SPEED: float = 0.02

@export var parent: Structure
@export var seats: RaftSeatsComponent
## Speed with one paddle. It grows with the square root of the number of paddles,
## so four are twice as fast as one.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var paddle_speed: float = 3.1
## Turning speed with one paddle. Grows the same way.
@export_range(0.0, 180.0, 1.0, "suffix:°/s") var turn_speed: float = 30.0
@export_range(0.0, 180.0, 1.0, "suffix:°/s") var max_turn_speed: float = 50.0
## How fast it picks up speed and stops. Higher is faster.
@export var drag: float = 0.9
@export var turn_drag: float = 1.6
## Water shallower than this under the hull stops it.
@export_range(0.0, 5.0, 0.05, "suffix:m") var draft: float = 0.35
## Packets per second while it moves.
@export_range(1.0, 20.0, 1.0) var send_rate: float = 10.0

# Every peer. Horizontal, in the world.
var _velocity: Vector3 = Vector3.ZERO
var _turn: float = 0.0
# Server.
var _tick: int = 0
var _send_left: float = 0.0
var _is_moving: bool = false
var _shape: BoxShape3D = null
# Clients. What the server sent last, moved on since then.
var _goal: Vector3 = Vector3.ZERO
var _goal_yaw: float = 0.0
var _guess_time: float = 0.0
var _last_tick: int = -1
var _water: WaterComponent = null

func _ready() -> void:
	if !parent or !parent.data or !seats:
		push_error("raft movement component is missing a reference")
		set_physics_process(false)
		return
	_goal = parent.global_position
	_goal_yaw = parent.global_rotation.y
	_shape = BoxShape3D.new()
	_shape.size = Vector3(parent.data.hull.x * 2.0, 0.8, parent.data.hull.y * 2.0)
	if !_is_server():
		_request_state.rpc_id(1)

func _physics_process(delta: float) -> void:
	if _is_server():
		_simulate(delta)
	else:
		_follow(delta)

static func find_in(node: Node) -> RaftMovementComponent:
	return ComponentFinder.find(node, RaftMovementComponent) as RaftMovementComponent

## Every peer. In m/s.
func get_speed() -> float:
	return _velocity.length()

func _is_server() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# --- Server and singleplayer ---

func _simulate(delta: float) -> void:
	if !is_instance_valid(_water):
		_water = WaterComponent.find_for(self)
	if _water == null:
		return
	var push := seats.get_push()
	var current := _water.get_current(parent.global_position)
	var is_pushed := !push.is_zero_approx() or !current.is_zero_approx()
	if is_pushed or _is_moving:
		var forward := parent.global_basis.z
		var goal := forward * _get_strength(push.y) * paddle_speed + current
		_velocity = _velocity.lerp(goal, 1.0 - exp(-drag * delta))
		var goal_turn := clampf(_get_strength(push.x) * turn_speed, -max_turn_speed, max_turn_speed)
		_turn = lerpf(_turn, deg_to_rad(goal_turn), 1.0 - exp(-turn_drag * delta))
		_move(delta)
	var was_moving := _is_moving
	# Pushing against a shore counts too, or it would stop and start all the time.
	_is_moving = is_pushed or _velocity.length() > _STOP_SPEED or absf(_turn) > _STOP_SPEED
	if !_is_moving:
		_velocity = Vector3.ZERO
		_turn = 0.0
	_share(delta, was_moving)

func _get_strength(push: float) -> float:
	return signf(push) * sqrt(absf(push))

# Turning and moving are tried apart, so it slides along a shore.
func _move(delta: float) -> void:
	var at := parent.global_position
	var yaw := parent.global_rotation.y
	if _fits(at, yaw + _turn * delta):
		yaw += _turn * delta
		parent.global_rotation.y = yaw
	else:
		_turn = 0.0
	for motion: Vector3 in [_velocity, Vector3(_velocity.x, 0.0, 0.0), Vector3(0.0, 0.0, _velocity.z)]:
		if _fits(at + motion * delta, yaw):
			_velocity = motion
			parent.global_position = at + motion * delta
			return
	_velocity = Vector3.ZERO

# False if a part of the hull would get into shallower water than it is in, or into
# something new. So it can always get away from where it is stuck.
func _fits(at: Vector3, yaw: float) -> bool:
	var points := parent.data.get_hull_points(at, yaw)
	var points_now := parent.data.get_hull_points(parent.global_position, parent.global_rotation.y)
	for i: int in points.size():
		var depth := _water.get_water_depth(points[i])
		if depth < draft and depth < _water.get_water_depth(points_now[i]):
			return false
	return !_is_blocked(at, yaw) or _is_blocked(parent.global_position, parent.global_rotation.y)

# Trees and rocks only exist near the players, other rafts everywhere. Players,
# zombies and items are pushed aside.
func _is_blocked(at: Vector3, yaw: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	# From just above the surface up.
	query.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, _water.get_surface() + 0.5, at.z))
	query.collision_mask = 1
	query.exclude = [parent.get_rid()]
	for result: Dictionary in parent.get_world_3d().direct_space_state.intersect_shape(query, 16):
		if result.collider is StaticBody3D and !((result.collider as Node).get_parent() is Terrain):
			return true
	return false

# Unreliable while it moves, because the next packet replaces a lost one. The one
# that says it stopped is reliable.
func _share(delta: float, was_moving: bool) -> void:
	if !NetworkHandler.using_multiplayer:
		return
	_send_left -= delta
	if was_moving and !_is_moving:
		_send_left = _REPEAT_TIME
		_tick += 1
		for peer: int in NetworkHandler.world_peers:
			_receive_stop.rpc_id(peer, _tick, _get_pose())
	elif _send_left <= 0.0 and (_is_moving or seats.get_rider_count() > 0):
		_send_left = 1.0 / send_rate if _is_moving else _REPEAT_TIME
		_tick += 1
		for peer: int in NetworkHandler.world_peers:
			_receive_move.rpc_id(peer, _tick, _get_pose(), Vector3(_velocity.x, _velocity.z, _turn))

# x and z of the position, and the yaw. The height never changes.
func _get_pose() -> Vector3:
	return Vector3(parent.global_position.x, parent.global_position.z, parent.global_rotation.y)

# --- Clients ---

func _follow(delta: float) -> void:
	if _guess_time < _MAX_GUESS_TIME:
		_guess_time += delta
		_goal += _velocity * delta
		_goal_yaw += _turn * delta
	if parent.global_position.is_equal_approx(_goal) and is_equal_approx(wrapf(_goal_yaw - parent.global_rotation.y, -PI, PI), 0.0):
		return
	if parent.global_position.distance_to(_goal) > _SNAP_DISTANCE:
		parent.global_position = _goal
		parent.global_rotation.y = _goal_yaw
		return
	var weight := 1.0 - exp(-8.0 * delta)
	parent.global_position = (parent.global_position + _velocity * delta).lerp(_goal, weight)
	parent.global_rotation.y = lerp_angle(parent.global_rotation.y + _turn * delta, _goal_yaw, weight)

# The relay doesn't keep unreliable packets in order, so old ones are skipped.
func _take(tick: int, pose: Vector3, motion: Vector3) -> void:
	if tick < _last_tick:
		return
	var is_first := _last_tick < 0
	_last_tick = tick
	_guess_time = 0.0
	_goal = Vector3(pose.x, parent.global_position.y, pose.y)
	_goal_yaw = pose.z
	_velocity = Vector3(motion.x, 0.0, motion.y)
	_turn = motion.z
	if is_first:
		parent.global_position = _goal
		parent.global_rotation.y = _goal_yaw

@rpc("authority", "call_remote", "unreliable")
func _receive_move(tick: int, pose: Vector3, motion: Vector3) -> void:
	_take(tick, pose, motion)

@rpc("authority", "call_remote", "reliable")
func _receive_stop(tick: int, pose: Vector3) -> void:
	_take(tick, pose, Vector3.ZERO)

# Server. For a peer that just got this raft: it was spawned where it was built.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		_receive_stop.rpc_id(multiplayer.get_remote_sender_id(), _tick, _get_pose())
