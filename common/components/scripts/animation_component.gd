class_name AnimationComponent extends Node

@export var parent : CharacterBody3D
@export var movement_component : MovementComponent
@export var blend_speed : float = 15

@onready var animation_tree: AnimationTree = %AnimationTree

var run_val : float = 0.0
var walk_val : float = 0.0
var jump_val : float = 0.0

func _process(delta: float) -> void:
	if !parent.is_local:
		return
	if !parent:
		push_error("no parent found in animation component")
	if !animation_tree:
		push_error("cannot find animation tree in animation component")
	
	if parent.is_on_floor():
		if movement_component.direction:
			if movement_component.sprinting:
				run_val = lerpf(run_val,1,blend_speed*delta)
				walk_val = lerpf(walk_val,0,blend_speed*delta)
				jump_val = lerpf(jump_val,0,blend_speed*delta)
			else:
				run_val = lerpf(run_val,0,blend_speed*delta)
				walk_val = lerpf(walk_val,1,blend_speed*delta)
				jump_val = lerpf(jump_val,0,blend_speed*delta)
		else:
			run_val = lerpf(run_val,0,blend_speed*delta)
			walk_val = lerpf(walk_val,0,blend_speed*delta)
			jump_val = lerpf(jump_val,0,blend_speed*delta)
	else:
		run_val = lerpf(run_val,0,blend_speed*delta)
		walk_val = lerpf(walk_val,0,blend_speed*delta)
		jump_val = lerpf(jump_val,1,blend_speed*delta)
	_update_tree()
	
	parent.move_and_slide()

func _update_tree() -> void:
	animation_tree["parameters/Run/blend_amount"] = run_val
	animation_tree["parameters/Walk/blend_amount"] = walk_val
	animation_tree["parameters/Jump/blend_amount"] = jump_val
