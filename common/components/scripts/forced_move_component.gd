class_name ForcedMoveComponent extends Node
## Lets the server move a player: teleport it or fling it. The owning peer
## controls its own position, so the server asks it to do the moving.

@export var parent: Player
## Optional. A carried player is let go first.
@export var knock: KnockComponent
## Optional. A rider leaves the raft first.
@export var ride: RideComponent
## How far a swimmer is lifted before a fling, because the water would hold it.
@export_range(0.0, 10.0, 0.1, "suffix:m") var water_lift: float = 3.0

func _ready() -> void:
	if !parent:
		push_error("forced move component has no parent")

static func find_in(node: Node) -> ForcedMoveComponent:
	return ComponentFinder.find(node, ForcedMoveComponent) as ForcedMoveComponent

## Server and singleplayer.
func teleport(at: Vector3) -> void:
	_send(at, Vector3.ZERO)

## Server and singleplayer. Gives the body this velocity where it stands.
func fling(velocity: Vector3) -> void:
	_send(Vector3.INF, velocity)

# Server and singleplayer.
func _send(at: Vector3, velocity: Vector3) -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return
	if knock and knock.carrier != null:
		knock.set_carrier(null)
	if ride:
		ride.force_off()
	if parent.is_local:
		_move(at, velocity)
	else:
		_receive_move.rpc_id(parent.get_multiplayer_authority(), at, velocity)

# Owning peer. An infinite position means to stay in place.
func _move(at: Vector3, velocity: Vector3) -> void:
	if at.is_finite():
		parent.global_position = at
	elif parent.is_swimming:
		parent.global_position.y += water_lift
	parent.velocity = velocity
	parent.reset_physics_interpolation()

# Owning client. any_peer, because a player's nodes belong to its owner and not to
# the server.
@rpc("any_peer", "call_remote", "reliable")
func _receive_move(at: Vector3, velocity: Vector3) -> void:
	if multiplayer.get_remote_sender_id() == 1 and parent.is_local:
		_move(at, velocity)
