class_name HandIKModifier extends SkeletonModifier3D
## Bends one arm so its hand matches the target's position and rotation. Place it
## under the Skeleton3D. Runs on the peer where it is active; visual only.

## Where the hand goes, with the hand bone's own axes (+Y towards the fingers).
@export var target: Node3D
@export var upper_arm_bone: StringName = &"RightArm"
@export var forearm_bone: StringName = &"RightForeArm"
@export var hand_bone: StringName = &"RightHand"
## Where the elbow points, in skeleton space.
@export var elbow_direction: Vector3 = Vector3(-0.6, -1.0, -0.2)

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
	skeleton.set_bone_global_pose(forearm, forearm_pose)
	skeleton.set_bone_global_pose(hand, goal)

static func find_in(node: Node) -> HandIKModifier:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HandIKModifier:
			return child as HandIKModifier
	return null

# Turns a bone so its +Y axis (along the bone) points at direction, keeping its twist.
func _point_y(basis_from: Basis, direction: Vector3) -> Basis:
	var from := basis_from.y.normalized()
	var to := direction.normalized()
	if to.is_zero_approx() or from.dot(to) < -0.999:
		return basis_from
	return Basis(Quaternion(from, to)) * basis_from
