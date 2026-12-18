class_name SwimPoseComponent extends Node
## Blends treading water and swimming over the normal animations while the player
## swims. Every peer, visual only: it follows Player.is_swimming and the synced
## walk and run amounts, so nothing extra is synced.

@export var parent: Player
@export var animation_tree: AnimationTree
## The model. The swimmer lies flat with its head in front of the body, so the
## owning peer moves its own model back to keep the head out of the camera.
@export var visual: Node3D
@export var first_person_offset: Vector3 = Vector3(0.0, 0.0, -1.2)
## Seconds to blend in and out.
@export var blend_time: float = 0.35
## Playback speed of the stroke at swimming and at sprinting speed.
@export var stroke_speed: float = 1.5
@export var sprint_stroke_speed: float = 2.3

var _amount: float = 0.0
var _visual_rest: Vector3 = Vector3.ZERO

func _ready() -> void:
	if !parent or !animation_tree or !visual:
		push_error("swim pose component is missing a reference")
		set_process(false)
		return
	_visual_rest = visual.position

func _process(delta: float) -> void:
	var is_posing := parent.is_swimming and !parent.is_dead and !parent.is_knocked
	var was_posing := _amount > 0.0
	_amount = move_toward(_amount, 1.0 if is_posing else 0.0, delta / maxf(blend_time, 0.01))
	if _amount <= 0.0 and !was_posing:
		return
	var run: float = animation_tree["parameters/Run/blend_amount"]
	var walk: float = animation_tree["parameters/Walk/blend_amount"]
	var moving := clampf(maxf(run, walk), 0.0, 1.0)
	animation_tree["parameters/Swim/blend_amount"] = _amount
	animation_tree["parameters/SwimMove/blend_amount"] = moving
	animation_tree["parameters/SwimSpeed/scale"] = lerpf(stroke_speed, sprint_stroke_speed, run)
	# Remote models are placed by VisualSmoothingComponent.
	if parent.is_local:
		visual.position = _visual_rest + first_person_offset * _amount * moving

static func find_in(node: Node) -> SwimPoseComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is SwimPoseComponent:
			return child as SwimPoseComponent
	return null
