extends MultiplayerSpawner

@export var network_player : PackedScene
@export var main_game : MainGame

@onready var level_manager : LevelManager = get_tree().root.get_node("MainGame/Systems/LevelManager")

var _next_item_id: int = 0

func _ready() -> void:
	if !main_game:
		push_error("main game not found in multiplayer spawner")
	spawn_path = get_tree().root.get_node("MainGame/World/EntityRoot").get_path()
	spawn_function = _spawn_entity
	multiplayer.peer_connected.connect(spawn_player)

func spawn_player(id : int) -> void:
	if !multiplayer.is_server():
		return
	var player := spawn({"type": "player", "id": id}) as Player
	if player:
		level_manager.place_player_at_level_spawn.call_deferred(player)

func spawn_dropped_item(scene_path: String, pos: Vector3, vel: Vector3, qty: int) -> Node:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return null
	_next_item_id += 1
	return spawn({
		"type": "item",
		"name": "Item_%d" % _next_item_id,
		"scene": scene_path,
		"pos": pos,
		"vel": vel,
		"qty": qty,
	})

func _spawn_entity(data: Dictionary) -> Node:
	match data.get("type", ""):
		"player":
			var player := network_player.instantiate() as Player
			player.name = str(data["id"])
			return player
		"item":
			var scene := load(data["scene"]) as PackedScene
			if !scene:
				push_error("MultiplayerSpawner failed to load item scene: ", data["scene"])
				return null

			var dropped := scene.instantiate() as Node3D
			dropped.name = data["name"]

			var interaction_comp := dropped.get_node_or_null("InteractionComponent") as InteractionComponent
			if interaction_comp:
				interaction_comp.quantity = data["qty"]

			dropped.position = data["pos"]
			if dropped is RigidBody3D:
				if NetworkHandler.using_multiplayer and !multiplayer.is_server():
					# Let the server simulate physics; clients follow MultiplayerSynchronizer
					dropped.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
					dropped.freeze = true
				else:
					dropped.linear_velocity = data["vel"]
			return dropped
	return null
