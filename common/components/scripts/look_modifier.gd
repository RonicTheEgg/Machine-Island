class_name LookModifier extends SkeletonModifier3D
## Bends the upper chest, neck and head towards where look_source points. Place
## it under the Skeleton3D. Adds to the playing animation. Runs on the peers
## where it is active; visual only, so nothing here is synced.

## Node whose +Z is the look direction (CameraRoot). May turn up to 90 degrees
## up or down.
@export var look_source: Node3D
## Bones that share the bend, from the lowest to the highest.
@export var bones: Array[StringName] = [&"UpperChest", &"Neck", &"Head"]
## How much of the bend is reached at each bone. The last one should be 1. The
## arms hang from the first bone, so they tilt by its amount too.
@export var reached: Array[float] = [0.25, 0.6, 1.0]
## Bend when looking straight up or down, in degrees. Smaller angles scale along.
@export_range(0.0, 90.0, 1.0) var max_pitch: float = 60.0
## Furthest the head turns sideways from the body, in degrees.
@export_range(0.0, 90.0, 1.0) var max_yaw: float = 70.0
## Higher follows look_source more tightly. Frame-rate independent.
@export var follow_speed: float = 15.0
## Optional. While this tree is off, a full-body animation (knocked, kneeling,
## dead) plays and the look would bend it, so the modifier rests.
@export var animation_tree: AnimationTree

# Eased look direction in radians. Yaw is in world space, so a turning body
# doesn't drag the head along. NAN until the first update.
var _yaw: float = NAN
var _pitch: float = 0.0

func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if !skeleton or !is_instance_valid(look_source) or !look_source.is_inside_tree():
		return
	if animation_tree and !animation_tree.active:
		_yaw = NAN
		return
	_follow_look(delta)

	var body_yaw := _get_yaw(skeleton.global_basis)
	var limit := deg_to_rad(max_yaw)
	var yaw := clampf(wrapf(_yaw - body_yaw, -PI, PI), -limit, limit)
	var pitch := _pitch * max_pitch / 90.0

	# Read every bone before moving one, so each turn starts from the animation.
	var indices := PackedInt32Array()
	var animated: Array[Basis] = []
	for bone: StringName in bones:
		var index := skeleton.find_bone(bone)
		if index < 0:
			return
		indices.append(index)
		animated.append(skeleton.get_bone_global_pose(index).basis)
	for i: int in indices.size():
		var share := reached[i] if i < reached.size() else 1.0
		var turn := Basis(Vector3.UP, yaw * share) * Basis(Vector3.RIGHT, pitch * share)
		var pose := skeleton.get_bone_global_pose(indices[i])
		pose.basis = turn * animated[i]
		skeleton.set_bone_global_pose(indices[i], pose)

static func find_in(node: Node) -> LookModifier:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is LookModifier:
			return child as LookModifier
	return null

func _follow_look(delta: float) -> void:
	var basis_now := look_source.global_basis.orthonormalized()
	var target_yaw := _get_yaw(basis_now)
	# Positive looks down, like CameraRoot's rotation.x.
	var target_pitch := asin(clampf(-basis_now.z.y, -1.0, 1.0))
	if is_nan(_yaw):
		_yaw = target_yaw
		_pitch = target_pitch
		return
	var weight := 1.0 - exp(-follow_speed * delta)
	_yaw = lerp_angle(_yaw, target_yaw, weight)
	_pitch = lerpf(_pitch, target_pitch, weight)

# The X axis stays level when looking up or down, so this also works at 90 degrees.
func _get_yaw(from: Basis) -> float:
	return atan2(-from.x.z, from.x.x)
