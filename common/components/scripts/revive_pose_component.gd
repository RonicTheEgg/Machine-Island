class_name RevivePoseComponent extends Node
## Kneels the reviving player down and stands it up again afterwards. Every peer,
## visual only. The owner's view also goes down to the kneeling eyes.

@export var parent: Player
@export var revive: ReviveComponent
@export var held_item: HeldItemComponent
@export var animation_tree: AnimationTree
@export var animation_player: AnimationPlayer
## Holds the first-person camera. Lowered for the owner while kneeling.
@export var camera_root: Node3D
@export var kneel_animation: StringName = &"revive/kneel"
@export var kneel_idle_animation: StringName = &"revive/kneel_idle"
@export var get_up_animation: StringName = &"revive/get_up"
## Kneeling down and getting up play this much faster than the clips.
@export var speed: float = 2.0
@export var blend_time: float = 0.25
## How far the owner's view goes down while kneeling, in metres.
@export var camera_drop: float = 0.8
@export var camera_move_time: float = 0.6

var _camera_height: float = 0.0
var _time_left: float = 0.0
var _is_kneeling: bool = false
var _camera_tween: Tween = null

func _ready() -> void:
	set_process(false)
	if !parent or !revive or !held_item or !animation_tree or !animation_player or !camera_root:
		push_error("revive pose component is missing a reference")
		return
	_camera_height = camera_root.position.y
	revive.reviving_changed.connect(_on_reviving_changed)

# Waits for the kneel or the get-up to finish.
func _process(delta: float) -> void:
	_time_left -= delta
	if _time_left > 0.0:
		return
	set_process(false)
	if _is_kneeling:
		animation_player.speed_scale = 1.0
		animation_player.play(kneel_idle_animation, blend_time)
	else:
		_give_back()

static func find_in(node: Node) -> RevivePoseComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is RevivePoseComponent:
			return child as RevivePoseComponent
	return null

func _on_reviving_changed(is_reviving: bool) -> void:
	# A knock or a death takes the body over; KnockPoseComponent or
	# DeathPoseComponent poses it from here.
	if parent.is_knocked or parent.is_dead:
		_is_kneeling = false
		set_process(false)
		_move_camera(_camera_height)
		return
	_is_kneeling = is_reviving
	held_item.update_hand()
	if is_reviving:
		animation_tree.active = false
		_play(kneel_animation)
		_move_camera(_camera_height - camera_drop)
	else:
		_play(get_up_animation)
		_move_camera(_camera_height)

func _play(animation: StringName) -> void:
	animation_player.speed_scale = speed
	animation_player.play(animation, blend_time)
	_time_left = animation_player.get_animation(animation).length / speed
	set_process(true)

func _give_back() -> void:
	if parent.is_knocked or parent.is_dead:
		return
	animation_player.speed_scale = 1.0
	animation_player.stop()
	animation_tree.active = true

func _move_camera(height: float) -> void:
	if !parent.is_local:
		return
	if _camera_tween:
		_camera_tween.kill()
	_camera_tween = create_tween()
	_camera_tween.tween_property(camera_root, "position:y", height, camera_move_time).set_trans(Tween.TRANS_SINE)
