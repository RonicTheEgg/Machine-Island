class_name HandIKModifier extends SkeletonModifier3D
## Bends one arm so its hand matches the target's position and rotation. Place it
## under the Skeleton3D. Runs on the peer where it is active; visual only.

const _FADE_START: float = PI * 0.83

## Where the hand goes, with the hand bone's own axes (+Y towards the fingers).
@export var target: Node3D
@export var upper_arm_bone: StringName = &"RightArm"
@export var forearm_bone: StringName = &"RightForeArm"
@export var hand_bone: StringName = &"RightHand"
## Where the elbow points, in skeleton space.
@export var elbow_direction: Vector3 = Vector3(-0.6, -1.0, -0.2)
## Part of the hand's turn around the arm that the upper arm and the forearm take
## over. A wrist that turns alone pinches the mesh.
@export_range(0.0, 1.0, 0.05) var upper_arm_twist: float = 0.4
@export_range(0.0, 1.0, 0.05) var forearm_twist: float = 0.8

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if !skeleton or !is_instance_valid(target) or !target.is_inside_tree():
		return
	var upper := skeleton.find_bone(upper_arm_bone)
	var forearm := skeleton.find_bone(forearm_bone)
	var hand := skeleton.find_bone(hand_bone)
	if upper < 0 or forearm < 0 or hand < 0:
		return

	var goal := (skeleton.global_transform.affine_inverse() * target.global_transform).orthonormalized()
	var upper_pose := skeleton.get_bone_global_pose(upper)
	var upper_length := skeleton.get_bone_pose_position(forearm).length()
	var forearm_length := skeleton.get_bone_pose_position(hand).length()
	var to_goal := goal.origin - upper_pose.origin
	var direction := to_goal.normalized()

	# Out of reach (looking far up): bring the shoulder along, so the hand never
	# leaves the target.
	var reach := (upper_length + forearm_length) * 0.98
	if to_goal.length() > reach:
		upper_pose.origin = goal.origin - direction * reach
		to_goal = direction * reach
	var distance := maxf(to_goal.length(), absf(upper_length - forearm_length) + 0.01)

	# Law of cosines: the elbow lies on a circle around the shoulder-hand line.
	var along := (upper_length ** 2 - forearm_length ** 2 + distance ** 2) / (2.0 * distance)
	var outwards := sqrt(maxf(upper_length ** 2 - along ** 2, 0.0))
	var elbow_side := elbow_direction.slide(direction).normalized()
	var elbow := upper_pose.origin + direction * along + elbow_side * outwards

	upper_pose.basis = _point_y(upper_pose.basis, elbow - upper_pose.origin)
	skeleton.set_bone_global_pose(upper, upper_pose)
	var forearm_pose := skeleton.get_bone_global_pose(forearm)
	forearm_pose.basis = _point_y(forearm_pose.basis, goal.origin - forearm_pose.origin)
	var twist := _get_twist(forearm_pose.basis * skeleton.get_bone_rest(hand).basis, goal.basis, forearm_pose.basis.y)
	# Half a turn can be shared either way round, so the share fades out towards it.
	# Without this the arm would flip over there.
	twist *= 1.0 - smoothstep(_FADE_START, PI, absf(twist))

	# Turning a bone around itself doesn't move the joints.
	upper_pose.basis = Basis(upper_pose.basis.y.normalized(), twist * upper_arm_twist) * upper_pose.basis
	skeleton.set_bone_global_pose(upper, upper_pose)
	forearm_pose.basis = Basis(forearm_pose.basis.y.normalized(), twist * forearm_twist) * forearm_pose.basis
	skeleton.set_bone_global_pose(forearm, forearm_pose)
	skeleton.set_bone_global_pose(hand, goal)

static func find_in(node: Node) -> HandIKModifier:
	return ComponentFinder.find(node, HandIKModifier) as HandIKModifier

# The angle of the turn from one basis to the other around the axis.
func _get_twist(from: Basis, to: Basis, axis: Vector3) -> float:
	var turn := (to.orthonormalized() * from.orthonormalized().inverse()).get_rotation_quaternion()
	var along := Vector3(turn.x, turn.y, turn.z).dot(axis.normalized())
	return wrapf(2.0 * atan2(along, turn.w), -PI, PI)

# Turns a bone so its +Y axis (along the bone) points at direction, keeping its twist.
func _point_y(basis_from: Basis, direction: Vector3) -> Basis:
	var from := basis_from.y.normalized()
	var to := direction.normalized()
	if to.is_zero_approx() or from.dot(to) < -0.999:
		return basis_from
	return Basis(Quaternion(from, to)) * basis_from
