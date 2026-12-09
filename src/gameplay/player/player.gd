class_name Player extends CharacterBody3D

var is_local : bool = false

func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())
	is_local = is_multiplayer_authority()
