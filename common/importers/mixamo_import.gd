@tool
class_name MixamoImport extends EditorScenePostImport
## Import script for Mixamo FBX files (Without Skin, In Place). Puts the animation
## onto the skeleton described by PROFILE and cuts it into the clips the profile
## lists for the file. Editor only: runs when Godot imports the file.
##
## Both skeletons stand in a T-pose at rest, so each Mixamo bone's turn away
## from its rest pose is given to the matching target bone. Bones that point in
## a slightly different direction at rest are lined up first. Only the hips
## move; their height is scaled to the target's legs.

const PROFILE: String = "res://src/resources/animation_definitions/player_retarget.tres"
const SOURCE_PREFIX: String = "mixamorig_"

func _post_import(scene: Node) -> Object:
	# Not from the cache: a profile loaded before its scripts or clips changed
	# would make an empty library.
	var profile := ResourceLoader.load(PROFILE, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as RetargetProfile
	if profile == null:
		push_error("mixamo import: no retarget profile at %s" % PROFILE)
		return scene
	var file := get_source_file().get_file()
	var clips: Array[RetargetClip] = []
	for clip: RetargetClip in profile.clips:
		if clip and clip.source_file == file:
			clips.append(clip)
	if clips.is_empty():
		push_warning("mixamo import: %s has no clips in the retarget profile" % file)
		return scene
	var player := _find_animation_player(scene)
	var skeleton := scene.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D
	if player == null or skeleton == null or player.get_animation_list().is_empty():
		push_error("mixamo import: %s has no skeleton or animation" % file)
		return scene
	var source := player.get_animation(player.get_animation_list()[0])
	var library := AnimationLibrary.new()
	for clip: RetargetClip in clips:
		var animation := retarget(source, skeleton, scene.get_path_to(skeleton), profile, clip)
		if animation == null:
			push_error("mixamo import: %s failed for clip %s, reimport the file" % [file, clip.name])
			return null
		library.add_animation(clip.name, animation)
	for library_name: StringName in player.get_animation_library_list():
		player.remove_animation_library(library_name)
	player.add_animation_library(&"", library)
	return scene

## Builds one clip for the target skeleton.
static func retarget(source: Animation, skeleton: Skeleton3D, skeleton_path: NodePath, profile: RetargetProfile, clip: RetargetClip) -> Animation:
	var source_bones := _Bones.from_skeleton(skeleton)
	var target_bones := _Bones.from_profile(profile)
	var source_rest := source_bones.global_rest()
	var target_rest := target_bones.global_rest()

	# Target bone to source bone, and each mapped bone's rest turned to point the
	# same way as its source bone.
	var mapping: Dictionary[int, int] = {}
	for target_name: StringName in profile.bone_map:
		var t := target_bones.find(target_name)
		var s := source_bones.find(SOURCE_PREFIX + profile.bone_map[target_name])
		if t >= 0 and s >= 0:
			mapping[t] = s
	var root := target_bones.find(profile.root_bone)
	var hips_source := source_bones.find(SOURCE_PREFIX + "Hips")
	var reference: Array[Quaternion] = []
	for t in target_bones.count():
		reference.append(target_rest.rotations[t])
		if mapping.has(t) and t != root:
			reference[t] = _line_up(t, mapping, target_bones, source_bones, target_rest, source_rest) * target_rest.rotations[t]

	var hips_target := target_bones.find(&"Hips")
	var scale := target_rest.positions[hips_target].y / maxf(source_rest.positions[hips_source].y, 0.001)
	var last_frame := floori(source.length * profile.fps + 0.5)
	var start := clampi(clip.start_frame, 0, last_frame)
	var end := last_frame if clip.end_frame < 0 else clampi(clip.end_frame, start, last_frame)
	var turn := Quaternion(Vector3.UP, deg_to_rad(clip.turn))

	var animation := Animation.new()
	animation.length = maxf(float(end - start), 1.0) / profile.fps
	animation.loop_mode = clip.loop_mode
	var tracks: Dictionary[int, int] = {}
	for t in target_bones.count():
		if mapping.has(t) or t == root:
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, NodePath("%s:%s" % [profile.skeleton_path, target_bones.names[t]]))
			tracks[t] = track
	var position_track := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(position_track, NodePath("%s:%s" % [profile.skeleton_path, profile.root_bone]))

	var start_offset := _hips_offset(source, source_bones, skeleton_path, start, profile.fps, scale, turn, hips_source)
	var end_offset := _hips_offset(source, source_bones, skeleton_path, end, profile.fps, scale, turn, hips_source)
	for frame in range(start, end + 1):
		var time := float(frame - start) / profile.fps
		var part := 0.0 if end == start else float(frame - start) / float(end - start)
		var pose := source_bones.global_pose(source, skeleton_path, float(frame) / profile.fps)
		var rotations: Array[Quaternion] = []
		rotations.resize(target_bones.count())
		for t in target_bones.order:
			var parent := target_bones.parents[t]
			var parent_rotation := Quaternion.IDENTITY if parent < 0 else rotations[parent]
			if clip.upper_body and (t == root or t == hips_target):
				rotations[t] = target_rest.rotations[t]
			elif t == root:
				rotations[t] = turn * _turn_from_rest(pose, source_rest, hips_source) * target_rest.rotations[t]
			elif mapping.has(t):
				rotations[t] = turn * _turn_from_rest(pose, source_rest, mapping[t]) * reference[t]
			else:
				rotations[t] = parent_rotation * target_bones.rests[t].basis.get_rotation_quaternion()
			if tracks.has(t):
				animation.rotation_track_insert_key(tracks[t], time, (parent_rotation.inverse() * rotations[t]).normalized())
		# The root goes where the Mixamo hips are, minus the offset between root and hips.
		var hips := turn * (pose.positions[hips_source] * scale) + _centering(clip.centering, part, start_offset, end_offset) + Vector3.UP * clip.height
		var root_position := hips - rotations[root] * target_bones.rests[hips_target].origin
		animation.position_track_insert_key(position_track, time, root_position)
	return animation

static func _find_animation_player(scene: Node) -> AnimationPlayer:
	if scene is AnimationPlayer:
		return scene as AnimationPlayer
	var found := scene.find_children("*", "AnimationPlayer", true, false)
	return null if found.is_empty() else found[0] as AnimationPlayer

# How far the source bone is turned from its rest, in world space.
static func _turn_from_rest(pose: _Pose, rest: _Pose, bone: int) -> Quaternion:
	return pose.rotations[bone] * rest.rotations[bone].inverse()

# Turn that makes the target bone point like its source bone at rest. Only for
# bones with one mapped child, because a hip or hand has no single direction.
static func _line_up(t: int, mapping: Dictionary[int, int], target_bones: _Bones, source_bones: _Bones, target_rest: _Pose, source_rest: _Pose) -> Quaternion:
	var child := -1
	for c in target_bones.count():
		if target_bones.parents[c] == t and mapping.has(c):
			if child >= 0:
				return Quaternion.IDENTITY
			child = c
	if child < 0 or source_bones.parents[mapping[child]] != mapping[t]:
		return Quaternion.IDENTITY
	var target_direction := (target_rest.positions[child] - target_rest.positions[t]).normalized()
	var source_direction := (source_rest.positions[mapping[child]] - source_rest.positions[mapping[t]]).normalized()
	if target_direction.is_zero_approx() or source_direction.is_zero_approx():
		return Quaternion.IDENTITY
	return Quaternion(target_direction, source_direction)

# Sideways position of the hips at a frame, after scaling and turning.
static func _hips_offset(source: Animation, bones: _Bones, skeleton_path: NodePath, frame: int, fps: float, scale: float, turn: Quaternion, hips: int) -> Vector3:
	var position := turn * (bones.global_pose(source, skeleton_path, float(frame) / fps).positions[hips] * scale)
	return Vector3(-position.x, 0.0, -position.z)

static func _centering(centering: RetargetClip.Centering, part: float, start_offset: Vector3, end_offset: Vector3) -> Vector3:
	match centering:
		RetargetClip.Centering.TO_END:
			return end_offset * part
		RetargetClip.Centering.FROM_START:
			return start_offset * (1.0 - part)
		RetargetClip.Centering.ALL:
			return end_offset
		RetargetClip.Centering.IN_PLACE:
			return start_offset.lerp(end_offset, part)
	return Vector3.ZERO

# World rotations and positions of every bone of a skeleton.
class _Pose:
	var rotations: Array[Quaternion] = []
	var positions: Array[Vector3] = []

# Bone names, parents and rests, from a Skeleton3D or a RetargetProfile.
class _Bones:
	var names: PackedStringArray = PackedStringArray()
	var parents: PackedInt32Array = PackedInt32Array()
	var rests: Array[Transform3D] = []
	## Parents before children.
	var order: PackedInt32Array = PackedInt32Array()
	## Where the skeleton sits in the imported scene.
	var base: Transform3D = Transform3D.IDENTITY

	static func from_skeleton(skeleton: Skeleton3D) -> _Bones:
		var bones := _Bones.new()
		for i in skeleton.get_bone_count():
			bones.names.append(skeleton.get_bone_name(i))
			bones.parents.append(skeleton.get_bone_parent(i))
			bones.rests.append(skeleton.get_bone_rest(i))
		var node: Node = skeleton
		while node is Node3D:
			bones.base = (node as Node3D).transform * bones.base
			node = node.get_parent()
		bones._sort()
		return bones

	static func from_profile(profile: RetargetProfile) -> _Bones:
		var bones := _Bones.new()
		bones.names = profile.bone_names
		bones.parents = profile.bone_parents
		bones.rests = profile.bone_rests
		bones._sort()
		return bones

	func count() -> int:
		return names.size()

	func find(bone_name: String) -> int:
		return names.find(bone_name)

	func global_rest() -> _Pose:
		var locals: Array[Transform3D] = rests.duplicate()
		return _to_global(locals)

	## The pose of the animation at a time. Bones without a track keep their rest.
	func global_pose(animation: Animation, skeleton_path: NodePath, time: float) -> _Pose:
		var locals: Array[Transform3D] = []
		for i in count():
			var rest := rests[i]
			var path := NodePath("%s:%s" % [skeleton_path, names[i]])
			var position := rest.origin
			var rotation := rest.basis.get_rotation_quaternion()
			var position_track := animation.find_track(path, Animation.TYPE_POSITION_3D)
			if position_track >= 0:
				position = animation.position_track_interpolate(position_track, time)
			var rotation_track := animation.find_track(path, Animation.TYPE_ROTATION_3D)
			if rotation_track >= 0:
				rotation = animation.rotation_track_interpolate(rotation_track, time)
			locals.append(Transform3D(Basis(rotation), position))
		return _to_global(locals)

	func _to_global(locals: Array[Transform3D]) -> _Pose:
		var pose := _Pose.new()
		pose.rotations.resize(count())
		pose.positions.resize(count())
		var base_rotation := base.basis.get_rotation_quaternion()
		for i in order:
			var parent := parents[i]
			var local_rotation := locals[i].basis.get_rotation_quaternion()
			if parent < 0:
				pose.rotations[i] = base_rotation * local_rotation
				pose.positions[i] = base * locals[i].origin
			else:
				pose.rotations[i] = pose.rotations[parent] * local_rotation
				pose.positions[i] = pose.positions[parent] + pose.rotations[parent] * locals[i].origin
		return pose

	func _sort() -> void:
		order = PackedInt32Array()
		var added: Dictionary[int, bool] = {}
		while order.size() < count():
			var progress := false
			for i in count():
				if added.has(i):
					continue
				if parents[i] < 0 or added.has(parents[i]):
					order.append(i)
					added[i] = true
					progress = true
			if !progress:
				push_error("mixamo import: the skeleton has a loop")
				return
