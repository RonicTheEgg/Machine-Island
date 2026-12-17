class_name CarryComponent extends Node
## Picks up a knocked player with the carry key and puts it down with the same
## key. While carrying, the hands are full (Player.is_carrying).
## Owning peer: reads the key and asks the server.
## Server: checks the carrier and the target, and drops the target when either
## stops being able to carry or be carried. Tells every peer, for the pose.

## Every peer. null when the hands are empty again.
signal carrying_changed(target: Player)

@export var parent: Player
@export var raycast: RayCast3D
## Distance the server accepts, from the player's feet.
@export var server_reach: float = 6.0

## Every peer. The carried player, or null.
var carried: Player = null

var _cached_collider: Object = null
var _cached_target: KnockComponent = null
# Server.
var _carried_knock: KnockComponent = null

func _ready() -> void:
	if !parent or !raycast:
		push_error("carry component is missing a reference")
		set_process(false)
		set_process_unhandled_input(false)
		return
	set_process_unhandled_input(parent.is_local)
	set_process(!NetworkHandler.using_multiplayer or multiplayer.is_server())
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		request_state.rpc_id(1)

# Server. Drops the target as soon as anything changes.
func _process(_delta: float) -> void:
	if _carried_knock == null:
		return
	var valid := is_instance_valid(_carried_knock) and _carried_knock.carrier == parent and _carried_knock.is_down()
	if !valid or parent.is_dead or parent.is_knocked:
		_put_down()

func _unhandled_input(event: InputEvent) -> void:
	if !event.is_action_pressed("carry") or parent.is_inventory_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if parent.is_carrying:
		_request(NodePath())
		return
	var target := get_target()
	if target and parent.has_free_hands():
		_request(target.parent.get_path())

static func find_in(node: Node) -> CarryComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is CarryComponent:
			return child as CarryComponent
	return null

## Local player. The knocked player looked at that can be picked up, or null.
func get_target() -> KnockComponent:
	if !parent.is_local or parent.is_dead or parent.is_knocked:
		return null
	var collider := raycast.get_collider()
	var player := KnockHitboxComponent.get_player(collider)
	if player == null or player == parent:
		return null
	# find_in() is a recursive search, so only run it for a new collider.
	if collider != _cached_collider or (_cached_target and !is_instance_valid(_cached_target)):
		_cached_collider = collider
		_cached_target = KnockComponent.find_in(player)
	return _cached_target if ReviveComponent.can_help(_cached_target) else null

## Server. Tells the asking peer what this player carries, for late joiners.
@rpc("any_peer", "call_remote", "reliable")
func request_state() -> void:
	if multiplayer.is_server() and carried != null:
		_receive.rpc_id(multiplayer.get_remote_sender_id(), carried.get_multiplayer_authority())

# Owning peer. An empty path puts down.
func _request(target_path: NodePath) -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_rpc.rpc_id(1, target_path)
	else:
		_handle(target_path)

# Server.
func _handle(target_path: NodePath) -> void:
	if target_path.is_empty():
		_put_down()
		return
	var player := get_node_or_null(target_path) as Player
	if player == null or player == parent or _carried_knock != null or !parent.has_free_hands():
		return
	var knock := KnockComponent.find_in(player)
	if !ReviveComponent.can_help(knock):
		return
	if parent.global_position.distance_to(player.global_position) > server_reach:
		return
	_carried_knock = knock
	knock.set_carrier(parent)
	_send(player)

# Server.
func _put_down() -> void:
	if _carried_knock == null:
		return
	if is_instance_valid(_carried_knock) and _carried_knock.carrier == parent:
		_carried_knock.set_carrier(null)
	_carried_knock = null
	_send(null)

# Server.
func _send(target: Player) -> void:
	_show(target)
	if NetworkHandler.using_multiplayer:
		_receive.rpc(target.get_multiplayer_authority() if target else 0)

func _show(target: Player) -> void:
	carried = target
	parent.is_carrying = target != null
	carrying_changed.emit(target)

# Server. Only the player's owner may carry with it.
@rpc("any_peer", "call_remote", "reliable")
func _request_rpc(target_path: NodePath) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == parent.get_multiplayer_authority():
		_handle(target_path)

# Other peers. any_peer, because a player's nodes belong to its owner.
@rpc("any_peer", "call_remote", "reliable")
func _receive(target_id: int) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	var target: Player = null
	if target_id != 0:
		target = parent.get_parent().get_node_or_null(str(target_id)) as Player
	_show(target)
