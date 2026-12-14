class_name Player extends CharacterBody3D

var is_local : bool = false
var is_inventory_open : bool = false

@onready var level_manager : LevelManager = get_tree().root.get_node("MainGame/Systems/LevelManager")

func _enter_tree() -> void:
	if !NetworkHandler.using_multiplayer:
		is_local = true
		return
	set_multiplayer_authority(name.to_int())
	is_local = is_multiplayer_authority()

func _ready() -> void:
	if is_local:
		setup_inventory()
		if NetworkHandler.using_multiplayer:
			_place_at_spawn_when_ready()

func _place_at_spawn_when_ready() -> void:
	var level_root := get_tree().root.get_node_or_null("MainGame/World/LevelRoot")
	while level_root and level_root.get_child_count() == 0:
		await get_tree().process_frame
	level_manager.place_player_at_level_spawn(self)
	if !multiplayer.is_server():
		get_node("/root/MainGame/Systems/MultiplayerSpawner").request_removed_items.rpc_id(1)

func setup_inventory() -> void:
	var hud_root := get_tree().current_scene.get_node_or_null("%HudRoot")
	if hud_root and hud_root.has_node("Inventory"):
		var inventory_ui := hud_root.get_node("Inventory") as InventoryUI
		inventory_ui.bind_inventory($Components/InventoryComponent)
		if !inventory_ui.inventory_toggled.is_connected(_on_inventory_toggled):
			inventory_ui.inventory_toggled.connect(_on_inventory_toggled)

func _on_inventory_toggled(is_open: bool) -> void:
	is_inventory_open = is_open
