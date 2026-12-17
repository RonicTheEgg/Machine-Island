class_name CarryPoseComponent extends Node
## Blends the carry idle, walk and run over the normal ones while the player
## carries someone. Every peer, visual only: it follows Player.is_carrying and
## the synced walk and run amounts, so nothing extra is synced.

@export var parent: Player
@export var animation_tree: AnimationTree
## Seconds to blend in and out.
@export var blend_time: float = 0.25

var _amount: float = 0.0

func _ready() -> void:
	if !parent or !animation_tree:
		push_error("carry pose component is missing a reference")
		set_process(false)

func _process(delta: float) -> void:
	var goal := 1.0 if parent.is_carrying else 0.0
	_amount = move_toward(_amount, goal, delta / maxf(blend_time, 0.01))
	animation_tree["parameters/Carry/blend_amount"] = _amount
	if _amount <= 0.0:
		return
	animation_tree["parameters/CarryRun/blend_amount"] = animation_tree["parameters/Run/blend_amount"]
	animation_tree["parameters/CarryWalk/blend_amount"] = animation_tree["parameters/Walk/blend_amount"]

static func find_in(node: Node) -> CarryPoseComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is CarryPoseComponent:
			return child as CarryPoseComponent
	return null
