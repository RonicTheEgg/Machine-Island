extends MultiplayerSpawner

@export var network_player : PackedScene

func _ready() -> void:
	# spawn_path = get_tree().root.get_node("MainGame/World/EntityRoot").get_path()
	multiplayer.peer_connected.connect(spawn_player)

func spawn_player(id : int) -> void:
	print("ran spawn")
	if !multiplayer.is_server():
		return
	print("spawned player")
	var player : Node = network_player.instantiate()
	print(str(id))
	player.name = str(id)
	
	get_node(spawn_path).call_deferred("add_child", player)
