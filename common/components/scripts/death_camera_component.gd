class_name DeathCameraComponent extends Node
## Pulls the view out of the dead player's head and circles the body like a
## drone. Owning peer only, visual only.

@export var parent: Player
@export var death: DeathComponent
## The first-person camera, used again after respawning.
@export var camera: Camera3D
@export var drone: Camera3D
## How long the view takes to pull out, in seconds.
@export var pull_out_time: float = 3.0
## Where the drone flies, in metres from the body.
@export var distance: float = 6.0
@export var height: float = 5.0
@export_range(-90.0, 90.0, 1.0, "suffix:°/s") var turn_speed: float = 8.0
## Height above the body the drone looks at, in metres.
@export var focus_height: float = 0.5
## The death animation falls backwards, so the body lies this far behind the
## player's position, in metres.
@export var body_offset: float = 1.5

var _time: float = 0.0
var _angle: float = 0.0
var _start: Transform3D = Transform3D.IDENTITY
# Part of the way to the drone's place that is free of trees and rocks.
var _free: float = 1.0
var _offset: float = 0.0

func _ready() -> void:
	set_process(false)
	if !parent or !death or !camera or !drone:
		push_error("death camera component is missing a reference")
		return
	if parent.is_local:
		death.died.connect(_on_died)
		death.respawned.connect(_on_respawned)

func _process(delta: float) -> void:
	_time += delta
	_angle += deg_to_rad(turn_speed) * delta
	var focus := parent.global_position - parent.global_basis.z * _offset + Vector3.UP * focus_height
	var arm := Vector3(sin(_angle) * distance, height - focus_height, cos(_angle) * distance)
	_free = lerpf(_free, _get_free_part(focus, arm), 1.0 - exp(-4.0 * delta))
	var place := focus + arm * _free
	var goal := Transform3D(Basis.IDENTITY, place).looking_at(focus)
	drone.global_transform = _start.interpolate_with(goal, smoothstep(0.0, pull_out_time, _time))

static func find_in(node: Node) -> DeathCameraComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is DeathCameraComponent:
			return child as DeathCameraComponent
	return null

# How far along the arm nothing is in the way, 0 to 1.
func _get_free_part(from: Vector3, arm: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + arm, 1, [parent.get_rid()])
	var hit := parent.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 1.0
	var hit_position: Vector3 = hit["position"]
	return clampf((from.distance_to(hit_position) - 0.5) / arm.length(), 0.2, 1.0)

func _on_died(_drops_items: bool) -> void:
	_time = 0.0
	_free = 1.0
	# From the current view: the eyes, or the knocked camera.
	var current := parent.get_viewport().get_camera_3d()
	var from := current if current else camera
	_start = from.global_transform.orthonormalized()
	# The player faces +Z, so the drone starts behind it.
	var behind := -parent.global_basis.z
	_angle = atan2(behind.x, behind.z)
	# A knocked body lies on the player's position instead of behind it.
	_offset = 0.0 if parent.is_knocked else body_offset
	drone.fov = from.fov
	drone.global_transform = _start
	drone.make_current()
	set_process(true)

func _on_respawned() -> void:
	set_process(false)
	camera.make_current()
