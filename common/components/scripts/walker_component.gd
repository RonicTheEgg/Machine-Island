class_name WalkerComponent extends Node
## Walks a CharacterBody3D to a point, turning to face where it goes, steps
## around what blocks it and stays out of deep water, unless it may swim. Server
## only; the position and rotation are synced from there.

const GRAVITY: float = 9.8
## Closer than this to its goal it has arrived, in metres.
const ARRIVE_DISTANCE: float = 0.6
## Slower than this part of its speed for STUCK_TIME counts as stuck.
const STUCK_SPEED: float = 0.25
const STUCK_TIME: float = 0.8
const SIDE_STEP_TIME: float = 1.0

@export var parent: CharacterBody3D
## Floats it in deep water. Without one it never goes in.
@export var swim: ZombieSwimComponent
## Bushes slow it down. Optional.
@export var undergrowth: UndergrowthComponent
## Water deeper than this ahead stops it, in metres.
@export_range(0.0, 10.0, 0.1, "suffix:m") var max_wade_depth: float = 1.0
## How far ahead it looks for water, in metres.
@export_range(0.0, 10.0, 0.1, "suffix:m") var look_ahead: float = 1.5

## Server. True while deep water ahead keeps it from its goal.
var is_blocked: bool = false
## Server.
var turn_speed: float = 6.0
## Server. True while it may go into deep water. It always swims on in water it is in.
var can_swim: bool = false

var _goal: Vector3 = Vector3.INF
var _speed: float = 0.0
var _face_point: Vector3 = Vector3.INF
var _water: WaterComponent = null
var _stuck_time: float = 0.0
var _side_step_left: float = 0.0
var _side: float = 1.0

func _ready() -> void:
	set_physics_process(false)
	if !parent:
		push_error("walker component is missing its parent")
		return
	set_physics_process(!NetworkHandler.using_multiplayer or multiplayer.is_server())

func _physics_process(delta: float) -> void:
	var velocity := parent.velocity
	var swimming := swim != null and swim.is_swimming()
	if !swimming:
		velocity.y = 0.0 if parent.is_on_floor() else velocity.y - GRAVITY * delta
	var wanted := Vector3.ZERO
	is_blocked = false
	var to_goal := _flat(_goal - parent.global_position) if _goal.is_finite() else Vector3.ZERO
	if _speed > 0.0 and to_goal.length() > ARRIVE_DISTANCE:
		var direction := to_goal.normalized()
		if _side_step_left > 0.0:
			_side_step_left -= delta
			direction = (direction + direction.cross(Vector3.UP) * _side * 1.5).normalized()
		_turn_toward(direction, delta)
		if _is_water_ahead(direction):
			is_blocked = true
		else:
			wanted = direction * (swim.limit_speed(_speed) if swimming else _speed * _get_speed_factor())
	elif _face_point.is_finite():
		var to_face := _flat(_face_point - parent.global_position)
		if !to_face.is_zero_approx():
			_turn_toward(to_face.normalized(), delta)
	if swimming:
		velocity = swim.get_velocity(velocity, wanted, delta)
	else:
		velocity.x = wanted.x
		velocity.z = wanted.z
	parent.velocity = velocity
	var before := parent.global_position
	parent.move_and_slide()
	_check_stuck(wanted, _flat(parent.global_position - before), delta)

static func find_in(node: Node) -> WalkerComponent:
	return ComponentFinder.find(node, WalkerComponent) as WalkerComponent

## Server. Walks to point at speed, in m/s.
func move_to(point: Vector3, speed: float) -> void:
	_goal = point
	_speed = speed
	_face_point = Vector3.INF

## Server. Stands still. Faces point if it is given.
func stop(point: Vector3 = Vector3.INF) -> void:
	_goal = Vector3.INF
	_speed = 0.0
	_face_point = point

## Server. True once it stands at its goal, or has none.
func has_arrived() -> bool:
	return !_goal.is_finite() or _flat(_goal - parent.global_position).length() <= ARRIVE_DISTANCE

func _get_speed_factor() -> float:
	return undergrowth.get_speed_factor() if undergrowth else 1.0

func _turn_toward(direction: Vector3, delta: float) -> void:
	var yaw := atan2(direction.x, direction.z)
	parent.rotation.y = rotate_toward(parent.rotation.y, yaw, turn_speed * delta)

# Deeper water ahead than here, so it can still walk out of water it is in.
func _is_water_ahead(direction: Vector3) -> bool:
	if swim != null and (can_swim or swim.is_swimming()):
		return false
	if !is_instance_valid(_water):
		_water = WaterComponent.find_for(self)
		if _water == null:
			return false
	var ahead := _water.get_depth(parent.global_position + direction * look_ahead)
	return ahead > max_wade_depth and ahead > _water.get_depth(parent.global_position)

# Something blocks it: it steps to one side for a moment.
func _check_stuck(wanted: Vector3, moved: Vector3, delta: float) -> void:
	if wanted.is_zero_approx() or delta <= 0.0:
		_stuck_time = 0.0
		return
	if moved.length() / delta < wanted.length() * STUCK_SPEED:
		_stuck_time += delta
	else:
		_stuck_time = maxf(_stuck_time - delta, 0.0)
	if _stuck_time > STUCK_TIME:
		_stuck_time = 0.0
		_side_step_left = SIDE_STEP_TIME
		_side = -_side

func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
