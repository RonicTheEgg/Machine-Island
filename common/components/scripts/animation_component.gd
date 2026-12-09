class_name AnimationComponent extends Node

@export var parent : CharacterBody3D
@export var movement_component : MovementComponent

@onready var animation_player: AnimationPlayer = %AnimationPlayer

func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())

func _process(delta: float) -> void:
	if !is_multiplayer_authority():
		return
	if !parent:
		push_error("no parent found in animation component")
	if !animation_player:
		push_error("cannot find animation player in animation component")
	
	if parent.is_on_floor():
		if movement_component.direction:
			if movement_component.sprinting:
				animation_player.play("run/Run")
			else:
				animation_player.play("walk/Walk")
		else:
			animation_player.play("idle/Idle")
	else:
		animation_player.play("jump/Jump")
	
	parent.move_and_slide()
