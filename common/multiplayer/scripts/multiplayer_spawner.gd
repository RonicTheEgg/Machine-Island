extends MultiplayerSpawner

@export var network_player : PackedScene
@export var main_game : MainGame

@onready var level_manager : LevelManager = get_tree().root.get_node("MainGame/Systems/LevelManager")

func _ready() -> void:
	if !main_game:
		push_error("main game not found in multiplayer spawner")
	spawn_path = get_tree().root.get_node("MainGame/World/EntityRoot").get_path()
	multiplayer.peer_connected.connect(spawn_player)

func spawn_player(id : int) -> void:
	if !multiplayer.is_server():
		return
	var player : Player = network_player.instantiate() as Player
	player.name = str(id)
	get_node(spawn_path).call_deferred("add_child", player)
	level_manager.place_player_at_level_spawn.call_deferred(player)
