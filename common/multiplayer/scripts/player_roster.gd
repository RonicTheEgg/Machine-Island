class_name PlayerRoster extends Node
## Knows who is in the session: names, colors, and who may run commands.
## Server: keeps the real list, kicks and bans.
## Clients: send their own profile, then follow the server's list. They only have
## it once the server has answered.
## Bans and operators last until the room closes.

## Every peer. The list changed in any way.
signal changed
## Server and singleplayer.
signal player_joined(info: PlayerInfo)
## Server. was_removed is true for a kick, a ban or a banned player joining.
signal player_left(info: PlayerInfo, was_removed: bool)

const GROUP: StringName = &"player_roster"
const BANNED_MESSAGE: String = "You are banned from this game."
const KICKED_MESSAGE: String = "The host kicked you."
## Names that mean something in commands.
const RESERVED_NAMES: Array[String] = ["me", "all"]

# A client that is not on the list sends its profile this often, in seconds,
# because the relay can drop packets.
const _ASK_INTERVAL: float = 2.0
# How long a removed player has to leave by itself, so it can read why.
const _REMOVAL_DELAY: float = 1.0

@export var entity_root: Node

# Every peer, by peer id, in the order they joined.
var _players: Dictionary[int, PlayerInfo] = {}
var _ask_left: float = 0.0
# Server. The install id of every registered peer, and the name behind each banned one.
var _install_ids: Dictionary[int, String] = {}
var _banned: Dictionary[String, String] = {}
# Server. Peers that were told to go.
var _removed: Dictionary[int, bool] = {}

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if !entity_root:
		push_error("player roster has no entity root")
	if !NetworkHandler.using_multiplayer:
		_register_host()
		return
	Events.host_play_requested.connect(_register_host)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

func _process(delta: float) -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.has_multiplayer_peer() or !multiplayer.get_peers().has(1):
		return
	_ask_left -= delta
	if _ask_left > 0.0 or _players.has(multiplayer.get_unique_id()):
		return
	_ask_left = _ASK_INTERVAL
	var profile := Settings.player
	_register.rpc_id(1, profile.player_name, profile.color_index, profile.install_id)

## The roster of the running game, or null.
static func find_for(node: Node) -> PlayerRoster:
	if node == null or !node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(GROUP) as PlayerRoster

## Every peer. In the order they joined, the host first.
func get_players() -> Array[PlayerInfo]:
	var players: Array[PlayerInfo] = []
	players.assign(_players.values())
	players.sort_custom(func(a: PlayerInfo, b: PlayerInfo) -> bool: return a.is_host() and !b.is_host())
	return players

## Every peer. null for a peer that hasn't sent its name yet.
func get_info(id: int) -> PlayerInfo:
	return _players.get(id)

## Every peer. The player's body in the world, or null.
func get_body(id: int) -> Player:
	if NetworkHandler.using_multiplayer:
		return entity_root.get_node_or_null(str(id)) as Player
	for child: Node in entity_root.get_children():
		if child is Player:
			return child
	return null

## Every peer. Upper and lower case don't matter. null if nobody has the name.
func find_by_name(player_name: String) -> PlayerInfo:
	for info: PlayerInfo in _players.values():
		if info.player_name.to_lower() == player_name.to_lower():
			return info
	return null

## Every peer. The only player whose name begins with this, or null.
func find_by_beginning(text: String) -> PlayerInfo:
	var found: PlayerInfo = null
	for info: PlayerInfo in _players.values():
		if info.player_name.to_lower().begins_with(text.to_lower()):
			if found:
				return null
			found = info
	return found

## Server.
func set_operator(id: int, is_operator: bool) -> void:
	var info := get_info(id)
	if !_is_in_charge() or info == null or info.is_host() or info.is_operator == is_operator:
		return
	info.is_operator = is_operator
	_send_list()

## Server. The player can join again.
func kick(id: int) -> void:
	if _is_in_charge() and _players.has(id) and id != 1:
		_remove(id, KICKED_MESSAGE)

## Server. The player can't join again until the room closes or it is unbanned.
func ban(id: int) -> void:
	if !_is_in_charge() or !_players.has(id) or id == 1:
		return
	_banned[_install_ids[id]] = get_info(id).player_name
	_remove(id, BANNED_MESSAGE)

## Server. Returns the name that was unbanned, or an empty text.
func unban(player_name: String) -> String:
	for install_id: String in _banned:
		var banned_name := _banned[install_id]
		if banned_name.to_lower() == player_name.to_lower():
			_banned.erase(install_id)
			return banned_name
	return ""

## Server.
func get_banned_names() -> Array[String]:
	var names: Array[String] = []
	names.assign(_banned.values())
	return names

func _is_in_charge() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# Server and singleplayer.
func _register_host() -> void:
	if !_players.has(1):
		_add(1, Settings.player.player_name, Settings.player.color_index)

# Server and singleplayer.
func _add(id: int, wanted_name: String, color_index: int) -> void:
	var info := PlayerInfo.new()
	info.id = id
	info.player_name = _get_free_name(wanted_name)
	info.color_index = PlayerProfile.clean_color(color_index)
	_players[id] = info
	_send_list()
	player_joined.emit(info)

# Server. Two players never have the same name, so commands always hit the right one.
func _get_free_name(wanted_name: String) -> String:
	var base := PlayerProfile.clean_name(wanted_name)
	if base.is_empty():
		var number := 1
		while find_by_name("Player %d" % number):
			number += 1
		return "Player %d" % number
	var free_name := base
	var count := 2
	while find_by_name(free_name) or RESERVED_NAMES.has(free_name.to_lower()):
		free_name = "%s (%d)" % [base, count]
		count += 1
	return free_name

# Server. Off the list at once, so it can't talk anymore. The relay's own kick
# doesn't say why, so the client is told first and leaves by itself.
func _remove(id: int, reason: String) -> void:
	_removed[id] = true
	_receive_removal.rpc_id(id, reason)
	_drop(id, true)
	await get_tree().create_timer(_REMOVAL_DELAY).timeout
	if multiplayer.get_peers().has(id):
		NetworkHandler.kick_peer(id)

# Server.
func _drop(id: int, was_removed: bool) -> void:
	var info := get_info(id)
	_install_ids.erase(id)
	if info == null:
		return
	_players.erase(id)
	_send_list()
	player_left.emit(info, was_removed)

# Server.
func _on_peer_disconnected(id: int) -> void:
	if !multiplayer.is_server():
		return
	_removed.erase(id)
	_drop(id, false)

# Server and singleplayer. The whole list, so the next one fixes a lost one. About
# 40 bytes per player, and only when someone joins, leaves or is promoted.
func _send_list() -> void:
	changed.emit()
	if NetworkHandler.using_multiplayer:
		_receive_list.rpc(_get_rows())

func _get_rows() -> Array:
	return get_players().map(func(info: PlayerInfo) -> Array: return info.to_row())

# Server. Sent again until the client sees itself on the list.
@rpc("any_peer", "call_remote", "reliable")
func _register(player_name: String, color_index: int, install_id: String) -> void:
	if !multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if _removed.has(id):
		return
	if _players.has(id):
		_receive_list.rpc_id(id, _get_rows())
		return
	if _banned.has(install_id):
		_remove(id, BANNED_MESSAGE)
		return
	_install_ids[id] = install_id.left(64)
	_add(id, player_name.left(64), color_index)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _receive_list(rows: Array) -> void:
	_players.clear()
	for row: Variant in rows:
		var info := PlayerInfo.from_row(row) if row is Array else null
		if info:
			_players[info.id] = info
	changed.emit()

# The removed client.
@rpc("authority", "call_remote", "reliable")
func _receive_removal(reason: String) -> void:
	NetworkHandler.leave_session(reason)
