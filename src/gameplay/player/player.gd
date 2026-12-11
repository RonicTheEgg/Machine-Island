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
	if NetworkHandler.using_multiplayer:
		level_manager.place_player_at_level_spawn(self)
		if is_multiplayer_authority():
			setup_inventory()
		return
	setup_inventory()

func setup_inventory() -> void:
	var hud_root := get_tree().current_scene.get_node_or_null("%HudRoot")
	if hud_root and hud_root.has_node("Inventory"):
		var inventory_ui := hud_root.get_node("Inventory") as InventoryUI
		inventory_ui.bind_inventory($Components/InventoryComponent)
