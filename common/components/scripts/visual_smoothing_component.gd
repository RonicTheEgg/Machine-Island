class_name VisualSmoothingComponent extends Node
## Smooths the visual model of an entity this peer does not control, so it
## glides between network updates instead of snapping. Runs on every peer, but
## only does anything for remote entities in multiplayer (never for the local
## player or in singleplayer). Visual only: collision and the synced transform
## are untouched, so nothing here needs syncing.

## The synced body whose transform the visual follows.
@export var parent : Node3D
## The visual model to smooth. It is made top_level on remote peers.
@export var visual : Node3D
## Higher follows the synced transform more tightly. Frame-rate independent.
@export var follow_speed : float = 15.0
## Beyond this distance the visual snaps instead (spawns, teleports, respawns).
@export var snap_distance : float = 4.0

## Extra yaw of the visual around the parent, in radians (set by BodyTurnComponent).
var yaw_offset : float = 0.0

var _active : bool = false
var _offset : Transform3D = Transform3D.IDENTITY

func _ready() -> void:
	if parent == null or visual == null:
		push_error("visual smoothing component is missing parent or visual")
		return
	_active = NetworkHandler.using_multiplayer and !parent.is_multiplayer_authority()
	if !_active:
		return
	_offset = parent.global_transform.affine_inverse() * visual.global_transform
	visual.top_level = true
	visual.global_transform = _target_transform()

func _process(delta : float) -> void:
	if !_active:
		return
	var target : Transform3D = _target_transform()
	if visual.global_position.distance_to(target.origin) > snap_distance:
		visual.global_transform = target
		return
	var weight : float = 1.0 - exp(-follow_speed * delta)
	var from_rotation : Quaternion = visual.global_basis.get_rotation_quaternion()
	var to_rotation : Quaternion = target.basis.get_rotation_quaternion()
	var smoothed_basis : Basis = Basis(from_rotation.slerp(to_rotation, weight)) * Basis.from_scale(target.basis.get_scale())
	visual.global_transform = Transform3D(smoothed_basis, visual.global_position.lerp(target.origin, weight))

## Every peer. Puts the visual on the synced transform now, for an entity that
## was just moved exactly (a carried player). Does nothing where it isn't active.
func snap() -> void:
	if _active:
		visual.global_transform = _target_transform()

## Every peer. The same for the position only: the turning stays smooth. For a
## player whose place is known exactly, but who looks around (a rider).
func snap_position() -> void:
	if _active:
		visual.global_position = _target_transform().origin

static func find_in(node: Node) -> VisualSmoothingComponent:
	return ComponentFinder.find(node, VisualSmoothingComponent) as VisualSmoothingComponent

func _target_transform() -> Transform3D:
	return parent.global_transform * Transform3D(Basis(Vector3.UP, yaw_offset), Vector3.ZERO) * _offset
