class_name AnimationComponent extends Node
## Blends the run, walk and jump animations from the movement state. Only the
## peer that controls the parent computes the blend; the MultiplayerSynchronizer
## replicates the blend amounts to other peers.

@export var parent : CharacterBody3D
@export var movement_component : MovementComponent
@export var blend_speed : float = 15.0

var run_val : float = 0.0
var walk_val : float = 0.0
var jump_val : float = 0.0

@onready var animation_tree : AnimationTree = %AnimationTree

func _process(delta : float) -> void:
	if !parent or !movement_component or !animation_tree:
		push_error("animation component is missing parent, movement component or animation tree")
		return
	if !parent.is_local:
		return
	
	# Clamped so a long frame cannot overshoot the target blend.
	var weight : float = minf(blend_speed * delta, 1.0)
	if parent.is_on_floor():
		if movement_component.direction:
			if movement_component.sprinting:
				run_val = lerpf(run_val, 1, weight)
				walk_val = lerpf(walk_val, 0, weight)
			else:
				run_val = lerpf(run_val, 0, weight)
				walk_val = lerpf(walk_val, 1, weight)
		else:
			run_val = lerpf(run_val, 0, weight)
			walk_val = lerpf(walk_val, 0, weight)
		jump_val = lerpf(jump_val, 0, weight)
	else:
		run_val = lerpf(run_val, 0, weight)
		walk_val = lerpf(walk_val, 0, weight)
		jump_val = lerpf(jump_val, 1, weight)
	_update_tree()

static func find_in(node : Node) -> AnimationComponent:
	if node == null:
		return null
	for child : Node in node.find_children("*", "", true, false):
		if child is AnimationComponent:
			return child as AnimationComponent
	return null

func _update_tree() -> void:
	animation_tree["parameters/Run/blend_amount"] = run_val
	animation_tree["parameters/Walk/blend_amount"] = walk_val
	animation_tree["parameters/Jump/blend_amount"] = jump_val
