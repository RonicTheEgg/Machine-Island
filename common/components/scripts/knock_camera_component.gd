class_name KnockCameraComponent extends Node
## Third-person camera around the knocked player's body; the mouse turns it.
## Owning peer only, visual only. Back to first person once the player stands.

@export var parent: Player
@export var knock: KnockComponent
## The first-person camera, used again after standing up.
@export var camera: Camera3D
@export var orbit: Camera3D
## Degrees per pixel the mouse moves on the screen, whatever the window size.
@export var sensitivity: float = 0.1
## Distance from the body, in metres.
@export var distance: float = 4.5
## Height above the body the camera looks at, in metres.
@export var focus_height: float = 0.8
@export_range(-89.0, 0.0, 1.0, "suffix:°") var min_pitch: float = -70.0
@export_range(-89.0, 89.0, 1.0, "suffix:°") var max_pitch: float = 10.0
## How long the view takes to move from the eyes to its place, in seconds.
@export var move_out_time: float = 0.6

## Owning peer. Where the camera looks, around the vertical axis. Crawling goes
## this way.
var yaw: float = 0.0

var _pitch: float = deg_to_rad(-25.0)
var _paused: bool = false
var _time: float = 0.0
var _start: Transform3D = Transform3D.IDENTITY
# Part of the arm that is free of trees and rocks.
var _free: float = 1.0

func _ready() -> void:
	set_process(false)
	if !parent or !knock or !camera or !orbit:
		push_error("knock camera component is missing a reference")
		return
	if !parent.is_local:
		return
	knock.state_changed.connect(_on_state_changed)
	Events.pause_toggled.connect(func(is_paused: bool) -> void: _paused = is_paused)
	Events.local_player_died.connect(_stop)

func _input(event: InputEvent) -> void:
	if !is_processing() or _paused or parent.is_inventory_open or parent.is_typing:
		return
	if event is InputEventMouseMotion:
		# Not relative: that is scaled by the window stretch.
		var motion := (event as InputEventMouseMotion).screen_relative
		yaw -= deg_to_rad(motion.x * sensitivity)
		_pitch = clampf(_pitch - deg_to_rad(motion.y * sensitivity), deg_to_rad(min_pitch), deg_to_rad(max_pitch))

func _process(delta: float) -> void:
	_time += delta
	var focus := parent.global_position + Vector3.UP * focus_height
	var arm := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch) * Vector3(0.0, 0.0, distance)
	_free = lerpf(_free, _get_free_part(focus, arm), 1.0 - exp(-10.0 * delta))
	var goal := Transform3D(Basis.IDENTITY, focus + arm * _free).looking_at(focus)
	orbit.global_transform = _start.interpolate_with(goal, smoothstep(0.0, move_out_time, _time))

static func find_in(node: Node) -> KnockCameraComponent:
	return ComponentFinder.find(node, KnockCameraComponent) as KnockCameraComponent

func _on_state_changed(state: KnockComponent.State) -> void:
	if state == KnockComponent.State.DOWN and !parent.is_dead:
		_start_orbit()
	elif state == KnockComponent.State.UP:
		_stop()

func _start_orbit() -> void:
	_time = 0.0
	_free = 1.0
	_start = camera.global_transform.orthonormalized()
	# Starts behind the player, looking the way it faced.
	var forward := parent.global_basis.z
	yaw = atan2(-forward.x, -forward.z)
	orbit.fov = camera.fov
	orbit.global_transform = _start
	orbit.make_current()
	set_process(true)

func _stop() -> void:
	if !is_processing():
		return
	set_process(false)
	if !parent.is_dead:
		camera.make_current()

# How far along the arm nothing is in the way, 0 to 1.
func _get_free_part(from: Vector3, arm: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + arm, 1, [parent.get_rid()])
	var hit := parent.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 1.0
	var hit_position: Vector3 = hit["position"]
	return clampf((from.distance_to(hit_position) - 0.3) / arm.length(), 0.1, 1.0)
