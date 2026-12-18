class_name ViewMotionComponent extends Node
## Adds bob, sway and recoil to the local player's camera and held item. Runs
## only for the local player and is visual only, so nothing here is synced.

## A value that follows a target with some overshoot.
class Spring:
	const MAX_STEP: float = 1.0 / 120.0

	var value: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	var stiffness: float
	var damping: float

	func _init(new_stiffness: float, new_damping: float) -> void:
		stiffness = new_stiffness
		damping = new_damping

	# Small fixed steps, so it behaves the same at any frame rate.
	func step(target: Vector3, delta: float) -> void:
		var steps := ceili(delta / MAX_STEP)
		for i: int in steps:
			var dt := delta / steps
			velocity += ((target - value) * stiffness - velocity * damping) * dt
			value += velocity * dt

## Longest frame that is simulated, so a hitch doesn't fling the view around.
const MAX_DELTA: float = 0.1

@export var parent: Player
@export var movement: MovementComponent
@export var camera_root: Node3D
@export var camera: Camera3D
## Parent of ViewAnchor, under the camera. Moves the hand and what it holds.
@export var item_sway: Node3D

@export_group("Strength")
## 0 turns camera motion off, for players who get motion sick.
@export_range(0.0, 2.0, 0.05) var camera_strength: float = 1.0
@export_range(0.0, 2.0, 0.05) var item_strength: float = 1.0

@export_group("Bob")
## Full left-right step cycles per metre walked.
@export var cycles_per_metre: float = 0.19
@export var camera_bob: Vector2 = Vector2(0.025, 0.035)
@export var item_bob: Vector2 = Vector2(0.036, 0.03)

@export_group("Sway")
## How far the item trails behind when looking around, in metres per radian/s.
@export var item_lag: float = 0.022
## Same, for the item's rotation, in degrees per radian/s.
@export var item_turn: float = 3.2
## Camera roll when turning, in degrees per radian/s.
@export var camera_turn_roll: float = 0.5
## Camera roll when strafing at walking speed, in degrees.
@export var strafe_roll: float = 1.2

@export_group("Sprint")
@export var sprint_fov: float = 6.0
@export var sprint_item_offset: Vector3 = Vector3(-0.03, -0.05, 0.05)

var _camera_rest: Transform3D = Transform3D.IDENTITY
var _rest_fov: float = 75.0
var _last_look: Vector2 = Vector2.ZERO
var _look_speed: Vector2 = Vector2.ZERO
var _step_phase: float = 0.0
var _time: float = 0.0
var _walk_amount: float = 0.0
var _sprint_amount: float = 0.0
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
# Degrees for the rotation springs, metres for the position springs.
var _camera_position := Spring.new(170.0, 17.0)
var _camera_rotation := Spring.new(130.0, 16.0)
var _item_position := Spring.new(120.0, 13.0)
var _item_rotation := Spring.new(110.0, 12.0)

func _ready() -> void:
	if !parent or !movement or !camera_root or !camera or !item_sway:
		push_error("view motion component is missing a reference")
		set_process(false)
		return
	set_process(parent.is_local)
	_camera_rest = camera.transform
	_rest_fov = camera.fov
	_last_look = _get_look()

func _process(delta: float) -> void:
	delta = minf(delta, MAX_DELTA)
	if delta <= 0.0:
		return
	_time += delta
	_update_look(delta)
	var strafe := _update_movement(delta)
	_update_landing()

	# Bob: the view dips twice per cycle (once per step) and shifts once.
	var side := sin(_step_phase) * _walk_amount
	var dip := -(0.5 + 0.5 * cos(_step_phase * 2.0)) * _walk_amount
	var breath := sin(_time * 1.7)

	_camera_position.step(Vector3.ZERO, delta)
	_camera_rotation.step(Vector3(0.0, 0.0, -strafe * strafe_roll - _look_speed.x * camera_turn_roll), delta)
	var camera_offset := Vector3(side * camera_bob.x, (dip + 0.5 * _walk_amount) * camera_bob.y * 2.0, 0.0)
	camera_offset += _camera_position.value
	var camera_angles := _camera_rotation.value + Vector3(breath * 0.12, 0.0, -side * 0.35)
	camera.transform = _camera_rest * _make_offset(camera_offset * camera_strength, camera_angles * camera_strength)
	camera.fov = _rest_fov + sprint_fov * _sprint_amount * camera_strength

	# The item trails the camera and the body, then catches up.
	var lag := Vector3(-_look_speed.x * item_lag - strafe * 0.02, -_look_speed.y * item_lag, 0.0)
	if !parent.is_on_floor():
		lag.y += clampf(-parent.velocity.y * 0.009, -0.06, 0.08)
	_item_position.step(lag + sprint_item_offset * _sprint_amount, delta)
	_item_rotation.step(Vector3(_look_speed.y, -_look_speed.x, -_look_speed.x * 0.8 - strafe * 1.2) * item_turn * Vector3(-1.0, -1.0, 1.0), delta)
	var item_offset := Vector3(side * item_bob.x, (dip + 0.5 * _walk_amount) * item_bob.y * 2.0 + breath * 0.004, 0.0)
	item_offset += _item_position.value
	var item_angles := _item_rotation.value + Vector3(dip * 2.5 + breath * 0.5, side * 1.5, -side * 2.0)
	item_sway.transform = _make_offset(item_offset * item_strength, item_angles * item_strength)

static func find_in(node: Node) -> ViewMotionComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ViewMotionComponent:
			return child as ViewMotionComponent
	return null

## Local player only. Kicks the camera at the moment a swing lands.
func play_swing(duration: float, punch: bool) -> void:
	if !parent.is_local:
		return
	_camera_rotation.velocity += Vector3(7.0, 0.0, -3.0) if !punch else Vector3(0.0, -6.0, 0.0)
	await get_tree().create_timer(duration * 0.45, false).timeout
	_camera_rotation.velocity += Vector3(-24.0, 5.0, 7.0) if !punch else Vector3(-8.0, 16.0, 6.0)
	_camera_position.velocity += Vector3(0.0, -0.1, -0.15) if !punch else Vector3(0.0, 0.0, -0.25)

## Local player only. Jolts the camera when the player gets hurt. strength is the
## part of the maximum health that was lost.
func play_hurt(strength: float) -> void:
	if !parent.is_local:
		return
	var jolt := lerpf(0.5, 1.5, clampf(strength * 2.0, 0.0, 1.0))
	_camera_rotation.velocity += Vector3(20.0, 0.0, 45.0 * (1.0 if randf() < 0.5 else -1.0)) * jolt

## Local player only. Shakes the camera when a hit lands on the guard.
func play_guard_hit(strength: float) -> void:
	if !parent.is_local:
		return
	_camera_rotation.velocity += Vector3(14.0, 0.0, 10.0 * (1.0 if randf() < 0.5 else -1.0)) * strength
	_camera_position.velocity += Vector3(0.0, -0.1, 0.35) * strength

func _get_look() -> Vector2:
	# Positive x looks right, positive y looks up.
	return Vector2(-parent.global_rotation.y, -camera_root.rotation.x)

func _update_look(delta: float) -> void:
	var look := _get_look()
	var turned := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y)
	_last_look = look
	var speed := (turned / delta).limit_length(5.0)
	_look_speed = _look_speed.lerp(speed, 1.0 - exp(-18.0 * delta))

# Returns the sideways speed, 1 being walking speed to the right.
func _update_movement(delta: float) -> float:
	var flat := Vector3(parent.velocity.x, 0.0, parent.velocity.z)
	var speed := flat.length()
	var on_floor := parent.is_on_floor()
	var walking := clampf(speed / movement.walk_speed, 0.0, 1.35) if on_floor else 0.0
	_walk_amount = lerpf(_walk_amount, walking, 1.0 - exp(-9.0 * delta))
	var sprinting := movement.sprinting and speed > movement.walk_speed * 1.1
	_sprint_amount = lerpf(_sprint_amount, 1.0 if sprinting else 0.0, 1.0 - exp(-7.0 * delta))
	if on_floor:
		_step_phase = fposmod(_step_phase + speed * cycles_per_metre * TAU * delta, TAU)
	# The player faces +Z, so its right is -X.
	return -(parent.global_basis.inverse() * flat).x / movement.walk_speed

func _update_landing() -> void:
	var on_floor := parent.is_on_floor()
	if on_floor and !_was_on_floor:
		var impact := clampf(_fall_speed / 10.0, 0.0, 1.5)
		_camera_position.velocity.y -= impact * 1.6
		_camera_rotation.velocity.x -= impact * 22.0
		_item_position.velocity.y -= impact * 1.3
	elif !on_floor and _was_on_floor and parent.velocity.y > 0.0:
		_item_position.velocity.y -= 0.5
		_camera_rotation.velocity.x -= 8.0
	_was_on_floor = on_floor
	_fall_speed = maxf(-parent.velocity.y, 0.0)

func _make_offset(offset: Vector3, degrees: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(degrees * (PI / 180.0)), offset)
