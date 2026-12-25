class_name ChatSystem extends Node
## Carries chat messages between the players and runs what starts with a slash.
## Clients: ask the server to send their text.
## Server: checks it, then sends it to everyone, or gives it to ChatCommands.
## Also works in singleplayer, for the commands.

## Every peer. A player said something.
signal message_received(sender: PlayerInfo, text: String)
## Every peer. The game itself says something, to everyone or only to this player.
signal notice_received(text: String)

const GROUP: StringName = &"chat_system"
const MAX_LENGTH: int = 150

# Server. A player can send this many messages at once, and gets one back per second.
const _BURST: float = 5.0

@export var roster: PlayerRoster
@export var entity_spawner: EntitySpawner
@export var zombie_spawner: ZombieSpawnerComponent
@export var rules: GameRules
@export var commands: ChatCommands

# Server. Messages each peer has left, and when that was worked out.
var _allowance: Dictionary[int, float] = {}
var _counted_at: Dictionary[int, float] = {}

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if !roster or !entity_spawner or !zombie_spawner or !rules or !commands:
		push_error("chat system is missing a reference")
		return
	commands.announced.connect(announce)
	roster.player_left.connect(_on_player_left)

## The chat of the running game, or null.
static func find_for(node: Node) -> ChatSystem:
	if node == null or !node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(GROUP) as ChatSystem

## Every peer. Says something as this peer's player, or runs a command.
func send(text: String) -> void:
	var cleaned := PlayerProfile.clean_text(text, MAX_LENGTH)
	if cleaned.is_empty():
		return
	if _is_in_charge():
		_handle(1, cleaned)
	else:
		_request_send.rpc_id(1, cleaned)

## Server and singleplayer. Tells everyone.
func announce(text: String) -> void:
	notice_received.emit(text)
	if NetworkHandler.using_multiplayer:
		_receive_notice.rpc(text)

## Server and singleplayer. Tells one player.
func reply(id: int, text: String) -> void:
	if id == 1:
		notice_received.emit(text)
	else:
		_receive_notice.rpc_id(id, text)

func _is_in_charge() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# Server and singleplayer.
func _handle(id: int, text: String) -> void:
	var sender := roster.get_info(id)
	if sender == null:
		return
	if text.begins_with("/"):
		var answer := commands.run(sender, text.substr(1))
		if !answer.is_empty():
			reply(id, answer)
		return
	message_received.emit(sender, text)
	if NetworkHandler.using_multiplayer:
		_receive_message.rpc(id, text)

# Server. False for a player that sends too much, which would fill everyone's relay
# budget.
func _take_allowance(id: int) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var left := minf(_allowance.get(id, _BURST) + now - _counted_at.get(id, now), _BURST)
	_counted_at[id] = now
	var is_allowed := left >= 1.0
	_allowance[id] = left - 1.0 if is_allowed else left
	return is_allowed

func _on_player_left(info: PlayerInfo, _was_removed: bool) -> void:
	_allowance.erase(info.id)
	_counted_at.erase(info.id)

# Server.
@rpc("any_peer", "call_remote", "reliable")
func _request_send(text: String) -> void:
	if !multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if !_take_allowance(id):
		return
	var cleaned := PlayerProfile.clean_text(text.left(MAX_LENGTH), MAX_LENGTH)
	if !cleaned.is_empty():
		_handle(id, cleaned)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _receive_message(id: int, text: String) -> void:
	var sender := roster.get_info(id)
	if sender:
		message_received.emit(sender, text)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _receive_notice(text: String) -> void:
	notice_received.emit(text)
