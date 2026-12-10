extends Node

const IP_ADDRESS : String = "127.0.0.1"
const PORT : int = 9999

@export var using_multiplayer : bool

var peer : ENetMultiplayerPeer

func start_server() -> void:
	print("server started")
	peer = ENetMultiplayerPeer.new()
	peer.create_server(PORT)
	multiplayer.multiplayer_peer = peer

func start_client() -> void:
	print("client started")
	peer = ENetMultiplayerPeer.new()
	peer.create_client(IP_ADDRESS, PORT)
	multiplayer.multiplayer_peer = peer
