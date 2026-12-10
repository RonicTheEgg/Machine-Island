class_name Player extends CharacterBody3D

var is_local : bool = false

@onready var level_manager : LevelManager = get_tree().root.get_node("MainGame/Systems/LevelManager")

func _enter_tree() -> void:
	if !NetworkHandler.using_multiplayer:
		is_local = true
		return
	set_multiplayer_authority(name.to_int())
	is_local = is_multiplayer_authority()

func _ready() -> void:
	if !NetworkHandler.using_multiplayer:
		return
	level_manager.place_player_at_level_spawn(self)
