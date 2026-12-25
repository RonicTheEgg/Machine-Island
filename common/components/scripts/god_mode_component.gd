class_name GodModeComponent extends Node
## The host's /god: the player flies, can't be hurt, spends no stamina or hunger
## and enemies don't notice it.
## Server and singleplayer: turns it on and off. Every peer: gets Player.is_god,
## which the other components read.

@export var parent: Player
@export var health: HealthComponent
## A knocked player is revived when it turns on.
@export var knock: KnockComponent
## Filled up, so nobody starts flying while drowning.
@export var stamina: StaminaComponent

func _ready() -> void:
	if !parent or !health or !knock or !stamina:
		push_error("god mode component is missing a reference")
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_state.rpc_id(1)

static func find_in(node: Node) -> GodModeComponent:
	return ComponentFinder.find(node, GodModeComponent) as GodModeComponent

## Server and singleplayer.
func set_enabled(enabled: bool) -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return
	if enabled and knock.is_down():
		knock.set_carrier(null)
		knock.revive()
	health.is_invulnerable = enabled
	_show(enabled)
	if NetworkHandler.using_multiplayer:
		_receive.rpc(enabled)

func _show(enabled: bool) -> void:
	parent.is_god = enabled
	if enabled and parent.is_local:
		stamina.restore()

# Other peers. any_peer, because a player's nodes belong to its owner and not to
# the server.
@rpc("any_peer", "call_remote", "reliable")
func _receive(enabled: bool) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_show(enabled)

# Server. For a peer that just got this node.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server() and parent.is_god:
		_receive.rpc_id(multiplayer.get_remote_sender_id(), true)
