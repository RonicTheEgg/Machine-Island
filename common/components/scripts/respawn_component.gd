class_name RespawnComponent extends Node
## Brings a dead player back at the level's default spawn when it asks for it.
## Owning peer: asks, and moves itself, because it controls its own position.
## Server: checks that the player is dead and ends the death.

@export var parent: Player
@export var death: DeathComponent

func _ready() -> void:
	if !parent or !death:
		push_error("respawn component is missing a reference")
		return
	if parent.is_local:
		death.respawned.connect(_move_to_spawn)

static func find_in(node: Node) -> RespawnComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is RespawnComponent:
			return child as RespawnComponent
	return null

## Owning peer.
func request_respawn() -> void:
	if !parent.is_local or !parent.is_dead:
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_respawn.rpc_id(1)
	else:
		death.revive()

# Owning peer.
func _move_to_spawn() -> void:
	if parent.level_manager:
		parent.level_manager.place_player_at_level_spawn(parent)

# Server. Only the player's owner may respawn it. If the player is already alive
# here, its owner missed the respawn and asks for the state again.
@rpc("any_peer", "call_remote", "reliable")
func _request_respawn() -> void:
	if !multiplayer.is_server() or multiplayer.get_remote_sender_id() != parent.get_multiplayer_authority():
		return
	if parent.is_dead:
		death.revive()
	else:
		death.request_state()
