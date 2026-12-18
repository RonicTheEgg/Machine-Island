class_name ReviveComponent extends Node
## Revives a knocked player that the local player holds interact on.
## Owning peer: runs the hold and asks the server to start and stop.
## Server: checks the reviver, the target and the distance every frame, pauses
## the target's bleed and revives it when the time is up. Tells every peer when
## the player kneels and stands, for RevivePoseComponent.

## Every peer.
signal reviving_changed(is_reviving: bool)

@export var parent: Player
@export var raycast: RayCast3D
@export_range(0.5, 60.0, 0.5, "suffix:s") var revive_time: float = 10.0
## Distance the server accepts, from the player's feet: the raycast's 4 m plus
## some for lag.
@export var server_reach: float = 6.0

## Local player. The knocked player looked at, or null. For the reticle.
var target: KnockComponent = null
## Local player. How far along the revive is, 0 to 1.
var progress: float = 0.0

var _is_holding: bool = false
var _hold_target: KnockComponent = null
var _hold_time: float = 0.0
var _cached_collider: Object = null
var _cached_target: KnockComponent = null
# Server.
var _reviving: KnockComponent = null
var _elapsed: float = 0.0

func _ready() -> void:
	if !parent or !raycast:
		push_error("revive component is missing a reference")
		set_process(false)

func _process(delta: float) -> void:
	if _is_server() and _reviving != null:
		_server_step(delta)
	if parent.is_local:
		_owner_step(delta)

static func find_in(node: Node) -> ReviveComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ReviveComponent:
			return child as ReviveComponent
	return null

## Every peer. Whether a knocked player can be revived and carried right now.
static func can_help(knock: KnockComponent) -> bool:
	return knock != null and knock.is_down() and knock.carrier == null and !knock.is_paused

func _is_server() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# Owning peer.
func _owner_step(delta: float) -> void:
	var looked_at := _find_target()
	target = looked_at if ReviveComponent.can_help(looked_at) or looked_at == _hold_target else null
	if _is_holding:
		_hold_time += delta
		progress = minf(_hold_time / revive_time, 1.0)
		var moving := Input.get_vector("move_right", "move_left", "move_backward", "move_forward") != Vector2.ZERO
		# The server didn't start it, or stopped it (done, target picked up, ...).
		var refused := _hold_time > 0.5 and !parent.is_reviving
		if !Input.is_action_pressed("interact") or looked_at != _hold_target or moving or refused:
			_stop_holding()
		return
	if target and Input.is_action_just_pressed("interact") and parent.has_free_hands():
		_is_holding = true
		_hold_target = target
		_hold_time = 0.0
		_request_start(target.parent)

func _stop_holding() -> void:
	if !_is_holding:
		return
	_is_holding = false
	_hold_target = null
	progress = 0.0
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_stop.rpc_id(1)
	else:
		_stop()

func _find_target() -> KnockComponent:
	if parent.is_inventory_open or parent.is_dead or parent.is_knocked or parent.is_swimming or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return null
	var collider := raycast.get_collider()
	var player := KnockHitboxComponent.get_player(collider)
	if player == null or player == parent:
		return null
	# find_in() is a recursive search, so only run it for a new collider.
	if collider != _cached_collider or (_cached_target and !is_instance_valid(_cached_target)):
		_cached_collider = collider
		_cached_target = KnockComponent.find_in(player)
	return _cached_target

# Owning peer.
func _request_start(player: Player) -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_start_rpc.rpc_id(1, player.get_path())
	else:
		_start(player)

# Server.
func _start(player: Player) -> void:
	var knock := KnockComponent.find_in(player)
	if _reviving != null or !ReviveComponent.can_help(knock) or !_can_reach(knock):
		return
	if !parent.has_free_hands() or parent.is_swimming:
		return
	_reviving = knock
	_elapsed = 0.0
	knock.set_paused(true)
	_send(true)

# Server.
func _stop() -> void:
	if _reviving == null:
		return
	if is_instance_valid(_reviving) and _reviving.is_down():
		_reviving.set_paused(false)
	_reviving = null
	_send(false)

# Server. The revive stops by itself when anything changes.
func _server_step(delta: float) -> void:
	var still_valid := is_instance_valid(_reviving) and _reviving.is_down() and _reviving.carrier == null
	if !still_valid or !_can_reach(_reviving) or parent.is_dead or parent.is_knocked or parent.is_carrying or parent.is_swimming:
		_stop()
		return
	_elapsed += delta
	if _elapsed >= revive_time:
		var knock := _reviving
		_reviving = null
		knock.revive()
		_send(false)

func _can_reach(knock: KnockComponent) -> bool:
	return parent.global_position.distance_to(knock.parent.global_position) <= server_reach

# Server.
func _send(on: bool) -> void:
	_show(on)
	if NetworkHandler.using_multiplayer:
		_receive.rpc(on)

func _show(on: bool) -> void:
	if parent.is_reviving == on:
		return
	parent.is_reviving = on
	reviving_changed.emit(on)

# Server. Only the player's owner may revive with it.
@rpc("any_peer", "call_remote", "reliable")
func _request_start_rpc(target_path: NodePath) -> void:
	if !multiplayer.is_server() or multiplayer.get_remote_sender_id() != parent.get_multiplayer_authority():
		return
	var player := get_node_or_null(target_path) as Player
	if player and player != parent:
		_start(player)

@rpc("any_peer", "call_remote", "reliable")
func _request_stop() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == parent.get_multiplayer_authority():
		_stop()

# Other peers. any_peer, because a player's nodes belong to its owner.
@rpc("any_peer", "call_remote", "reliable")
func _receive(on: bool) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_show(on)
