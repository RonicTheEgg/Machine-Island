extends Node

@export var using_multiplayer : bool

var peer : NodeTunnelPeer

func _ready() -> void:
	if !using_multiplayer:
		return
	peer = NodeTunnelPeer.new()
	
	peer.error.connect(
		func(error_msg : String) -> void:
			push_error("nodetunnel error: ", error_msg)
	)
	
	peer.connect_to_relay("us-east.nodetunnel.io:8080", "1bwa9ny41dqzpim")
	multiplayer.multiplayer_peer = peer
	
	print("Authenticating")
	await peer.authenticated
	print("peer authenticated")

func start_server() -> void:
	peer.host_room(true, "My Room")
	
	print("hosting room...")
	await peer.room_connected
	var room_id : String = peer.get_room_id()
	print("connected to room: ", room_id)

func start_client(room_id : String) -> void:
	peer.join_room(room_id)
	
	print("joining room...")
	await peer.room_connected
	var connected_room_id : String = peer.get_room_id()
	print("connected to room: ", connected_room_id)

func kick_peer(id: int) -> void:
	multiplayer.multiplayer_peer.disconnect_peer(id)


func host_room() -> void:
	peer.host_room(true, "My Room")
	
	print("Hosting room...")
	await peer.room_connected
	var room_id : String = peer.get_room_id()
	print("Connected to room: ", room_id)
