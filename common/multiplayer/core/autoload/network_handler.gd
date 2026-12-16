extends Node
## Connection layer between the game and the NodeTunnel relay. Autoload; runs on
## every peer but only manages this peer's own connection, so nothing here is
## synced. Results go out through Events: relay_authenticated, room_hosted,
## room_joined and network_error.

enum State { OFFLINE, AUTHENTICATING, READY, HOSTING, JOINING, IN_ROOM }

const RELAY_ADDRESS : String = "us-east.nodetunnel.io:8080"
const APP_ID : String = "1bwa9ny41dqzpim"
const ROOM_METADATA : String = "My Room"

@export var using_multiplayer : bool

var peer : NodeTunnelPeer
var state : State = State.OFFLINE

func _ready() -> void:
	if !using_multiplayer:
		return
	peer = NodeTunnelPeer.new()
	peer.error.connect(_on_peer_error)
	peer.authenticated.connect(_on_authenticated)
	peer.room_connected.connect(_on_room_connected)
	state = State.AUTHENTICATING
	print("Authenticating")
	peer.connect_to_relay(RELAY_ADDRESS, APP_ID)
	multiplayer.multiplayer_peer = peer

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
