class_name WorldStarter extends Node
## Starts the world from one seed, the same on every peer. No level exists before.
## Singleplayer: starts right away. Server: picks the seed when the host presses
## Play, sends it to everyone, and spawns each player once that peer has built the
## world. Clients: ask for the seed when they join, build the world and report back.

# No world has started here yet. Real seeds are never negative.
const _NO_SEED: int = -1
# A client without an answer asks or reports this often, in seconds.
const _ASK_INTERVAL: float = 2.0

@export var level_manager: LevelManager
@export var entity_spawner: EntitySpawner
## Only the host's copy matters. Says which seed to use.
@export var rules: GameRules

# Every peer. Clients get the server's.
var _seed: int = _NO_SEED
var _ask_left: float = 0.0

func _ready() -> void:
	NetworkHandler.world_peers.clear()
	if !level_manager or !entity_spawner or !rules:
		push_error("world starter is missing a reference")
		set_process(false)
		return
	if !NetworkHandler.using_multiplayer:
		set_process(false)
		_start(rules.pick_seed())
		return
	level_manager.level_loaded.connect(_on_level_loaded)
	Events.host_play_requested.connect(_on_host_play_requested)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

# Client. Repeats both requests until they are answered, because the relay can
# drop packets and the host may still be in its menu.
func _process(delta: float) -> void:
	_ask_left -= delta
	if _ask_left > 0.0:
		return
	_ask_left = _ASK_INTERVAL
	if !multiplayer.has_multiplayer_peer() or !multiplayer.get_peers().has(1):
		return
	if _seed == _NO_SEED:
		_request_seed.rpc_id(1)
	elif entity_spawner.has_player(multiplayer.get_unique_id()):
		set_process(false)
	elif level_manager.has_level():
		_report_ready.rpc_id(1)

static func find_in(node: Node) -> WorldStarter:
	return ComponentFinder.find(node, WorldStarter) as WorldStarter

## Every peer. True once this peer knows the seed, also while it still builds.
func has_started() -> bool:
	return _seed != _NO_SEED

## Every peer. The seed of this world, or -1 before it has started.
func get_seed() -> int:
	return _seed

# Every peer, once.
func _start(world_seed: int) -> void:
	if has_started():
		return
	_seed = world_seed
	print("world seed: %d" % world_seed)
	Events.world_started.emit()
	if NetworkHandler.using_multiplayer:
		# Building freezes the game for a moment. Let the menu draw its message first.
		await get_tree().process_frame
		await get_tree().process_frame
	level_manager.load_level(LevelManager.MAP, world_seed)

# Host.
func _on_host_play_requested() -> void:
	if has_started() or !multiplayer.is_server():
		return
	set_process(false)
	_start(rules.pick_seed())
	_receive_seed.rpc(_seed)

func _on_level_loaded() -> void:
	if multiplayer.is_server():
		entity_spawner.spawn_player(multiplayer.get_unique_id())
	else:
		_ask_left = 0.0

func _on_peer_disconnected(id: int) -> void:
	NetworkHandler.world_peers.erase(id)

# Server.
@rpc("any_peer", "call_remote", "reliable")
func _request_seed() -> void:
	if multiplayer.is_server() and has_started():
		_receive_seed.rpc_id(multiplayer.get_remote_sender_id(), _seed)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _receive_seed(world_seed: int) -> void:
	_start(world_seed)

# Server. A client that built its world faster than the host asks again.
@rpc("any_peer", "call_remote", "reliable")
func _report_ready() -> void:
	if !multiplayer.is_server() or !level_manager.has_level():
		return
	var id := multiplayer.get_remote_sender_id()
	if !NetworkHandler.world_peers.has(id):
		NetworkHandler.world_peers.append(id)
	entity_spawner.spawn_player(id)
