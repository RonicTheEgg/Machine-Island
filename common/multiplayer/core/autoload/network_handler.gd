extends Node
## Connection layer between the game and the NodeTunnel relay. Autoload; runs on
## every peer but only manages this peer's own connection, so nothing here is
## synced. Results go out through Events: relay_authenticated, room_hosted,
## room_joined, network_error and session_ended.

enum State { OFFLINE, AUTHENTICATING, READY, HOSTING, JOINING, IN_ROOM }

const RELAY_ADDRESS : String = "us-east.nodetunnel.io:8080"
const APP_ID : String = "1bwa9ny41dqzpim"
const ROOM_METADATA : String = "My Room"
const HOST_LEFT_MESSAGE : String = "The host left the game."
const CONNECTION_LOST_MESSAGE : String = "Lost connection to the server."

@export var using_multiplayer : bool

var peer : NodeTunnelPeer
var state : State = State.OFFLINE

# Why the last session ended; read once by the main menu after the reload.
var _disconnect_reason : String = ""
# Guards _end_session so several disconnect signals only end the session once.
var _ending : bool = false

func _ready() -> void:
	if !using_multiplayer:
		return
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_connect_to_relay()

func _process(_delta : float) -> void:
	# NodeTunnel has no signal for the relay connection itself dropping, so
	# watch the peer status while in a room (host and clients).
	if state != State.IN_ROOM or _ending or peer == null:
		return
	if peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		_request_end_session(CONNECTION_LOST_MESSAGE)

## True once the relay has authenticated and no host or join is in progress.
func can_start_room() -> bool:
	return state == State.READY

func start_server() -> void:
	if !can_start_room():
		push_warning("cannot host: relay not ready or already hosting/joining")
		return
	state = State.HOSTING
	print("hosting room...")
	peer.host_room(true, ROOM_METADATA)

func start_client(room_id : String) -> void:
	if !can_start_room():
		push_warning("cannot join: relay not ready or already hosting/joining")
		return
	state = State.JOINING
	print("joining room...")
	peer.join_room(room_id)

func kick_peer(id : int) -> void:
	multiplayer.multiplayer_peer.disconnect_peer(id)

## Returns why the last session ended and clears it, so it is shown only once.
## Empty if the session was not ended by a disconnect.
func take_disconnect_reason() -> String:
	var reason : String = _disconnect_reason
	_disconnect_reason = ""
	return reason

func _connect_to_relay() -> void:
	peer = NodeTunnelPeer.new()
	peer.error.connect(_on_peer_error)
	peer.authenticated.connect(_on_authenticated)
	peer.room_connected.connect(_on_room_connected)
	peer.forced_disconnect.connect(_on_forced_disconnect)
	state = State.AUTHENTICATING
	print("Authenticating")
	peer.connect_to_relay(RELAY_ADDRESS, APP_ID)
	multiplayer.multiplayer_peer = peer

# Deferred so the peer is never closed from inside its own signal callback.
func _request_end_session(reason : String) -> void:
	if _ending:
		return
	_ending = true
	_end_session.call_deferred(reason)

func _end_session(reason : String) -> void:
	var was_in_room : bool = state == State.IN_ROOM
	print("session ended: ", reason)
	if peer != null:
		peer.close()
	peer = null
	state = State.OFFLINE
	_ending = false
	if was_in_room:
		_disconnect_reason = reason
		Events.session_ended.emit(reason)
	else:
		Events.network_error.emit(reason)
	# A fresh peer; the menu re-enables Host and Join once it authenticates.
	_connect_to_relay()

func _on_authenticated() -> void:
	state = State.READY
	print("peer authenticated")
	Events.relay_authenticated.emit()

func _on_room_connected() -> void:
	var room_id : String = peer.get_room_id()
	print("connected to room: ", room_id)
	match state:
		State.HOSTING:
			state = State.IN_ROOM
			Events.room_hosted.emit(room_id)
		State.JOINING:
			state = State.IN_ROOM
			Events.room_joined.emit(room_id)

func _on_peer_error(error_msg : String) -> void:
	push_error("nodetunnel error: ", error_msg)
	# A failed host or join drops back to READY so the player can retry.
	# A failed authentication stays OFFLINE.
	match state:
		State.AUTHENTICATING:
			state = State.OFFLINE
		State.HOSTING, State.JOINING:
			state = State.READY
	Events.network_error.emit(error_msg)

# The relay kicks everyone from the room when the host disconnects.
func _on_forced_disconnect() -> void:
	if state == State.OFFLINE or state == State.AUTHENTICATING:
		return
	_request_end_session(HOST_LEFT_MESSAGE)

# Clients only: the multiplayer API lost the host.
func _on_server_disconnected() -> void:
	if state != State.IN_ROOM:
		return
	_request_end_session(HOST_LEFT_MESSAGE)
