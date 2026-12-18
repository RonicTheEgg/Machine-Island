class_name KnockComponent extends Node
## Keeps a player alive at 0 health for a while, so others can revive or carry
## it before it bleeds out. Multiplayer only: in singleplayer 0 health is death.
## Server: the only one that changes the state, the bleed and the carrier.
## Every peer: follows the server's events and drains the bleed by itself in
## between, so nothing is sent every frame.

## Every peer.
signal state_changed(state: State)
## Every peer. After every event that changes the bleed, or stops or starts it.
## Between events, read bleed.
signal bleed_changed(bleed: float, paused: bool)
## Every peer. null when put down.
signal carrier_changed(carrier: Player)
## Every peer. The carried player struggled free; carrier_changed(null) follows.
signal broke_free
## Server only. Emitted once, when the bleed runs out or the player gives up.
signal bled_out

enum State {
	## Standing, normal play.
	UP,
	## At 0 health, crawling and bleeding.
	DOWN,
	## Revived, playing the stand-up before control comes back.
	GETTING_UP,
}

@export var parent: Player
@export var health: HealthComponent
@export var death: DeathComponent
## Bleed when knocked down. Damage taken while down comes off it, point for point.
@export var max_bleed: float = 100.0
## Time the full bleed lasts without damage.
@export_range(1.0, 600.0, 1.0, "suffix:s") var bleed_time: float = 60.0
## Health after a revive.
@export_range(1, 100) var revive_health: int = 20
## How long standing up after a revive takes; the player can't act meanwhile.
@export_range(0.0, 10.0, 0.1, "suffix:s") var get_up_time: float = 4.1
## How far in front of the carrier a player is put down, in metres.
@export var put_down_distance: float = 1.6

## Every peer. Read only.
var state: State = State.UP
## Every peer. Read only. Drains by itself while down and not paused.
var bleed: float = 0.0
## Every peer. Read only. True while someone revives this player.
var is_paused: bool = false
## Every peer. Read only. The player carrying this one, or null.
var carrier: Player = null

var _get_up_left: float = 0.0
# Server. So the bleed-out fires once.
var _has_bled_out: bool = false

func _ready() -> void:
	if !parent or !health or !death:
		push_error("knock component is missing a reference")
		set_process(false)
		return
	death.respawned.connect(_on_respawned)
	if _is_server():
		health.hit_at_zero.connect(_on_hit_at_zero)
	elif NetworkHandler.using_multiplayer:
		request_state.rpc_id(1)

func _process(delta: float) -> void:
	if state == State.GETTING_UP:
		_get_up_left -= delta
		if _get_up_left <= 0.0:
			_set_state(State.UP)
		return
	if state != State.DOWN or parent.is_dead:
		return
	if !is_paused:
		bleed = maxf(bleed - max_bleed / bleed_time * delta, 0.0)
	if !_is_server():
		return
	# The carrier may have left the game.
	if carrier != null and !is_instance_valid(carrier):
		set_carrier(null)
	if bleed <= 0.0:
		_bleed_out()

static func find_in(node: Node) -> KnockComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is KnockComponent:
			return child as KnockComponent
	return null

## Every peer. Down and not dead: can be revived or carried.
func is_down() -> bool:
	return state == State.DOWN and !parent.is_dead

## Server and singleplayer. Knocks the player down instead of killing it.
## Returns false where there is no knocked state (singleplayer, or already dead).
func try_knock() -> bool:
	if !_is_server() or !NetworkHandler.using_multiplayer or parent.is_dead:
		return false
	_has_bled_out = false
	_send(State.DOWN, max_bleed, false, null)
	return true

## Server. Back up with revive_health, then the stand-up.
func revive() -> void:
	if !_is_server() or !is_down():
		return
	health.restore(revive_health)
	_send(State.GETTING_UP, 0.0, false, null)

## Server. Pauses the bleed while someone revives this player.
func set_paused(paused: bool) -> void:
	if _is_server() and is_down() and paused != is_paused:
		_send(state, bleed, paused, carrier)

## Server. new_carrier picks this player up, null puts it down in front of the
## old carrier.
func set_carrier(new_carrier: Player) -> void:
	if !_is_server() or new_carrier == carrier:
		return
	if new_carrier != null and !is_down():
		return
	var put_down_at := Vector3.INF
	if new_carrier == null and is_instance_valid(carrier):
		put_down_at = _get_put_down_position(carrier)
	_send(state, bleed, false if new_carrier else is_paused, new_carrier, put_down_at)

## Owning peer. Bleeds out at once.
func request_give_up() -> void:
	if !parent.is_local or !is_down():
		return
	if _is_server():
		_give_up()
	else:
		_request_give_up.rpc_id(1)

## Owning peer. Gets out of the carrier's arms.
func request_struggle() -> void:
	if !parent.is_local or carrier == null:
		return
	if _is_server():
		_struggle_free()
	else:
		_request_struggle.rpc_id(1)

## Server. Tells the asking peer the whole state, for late joiners.
@rpc("any_peer", "call_remote", "reliable")
func request_state() -> void:
	if !multiplayer.is_server() or state == State.UP:
		return
	_receive.rpc_id(multiplayer.get_remote_sender_id(), state, bleed, is_paused, _carrier_id(carrier), Vector3.INF)

func _is_server() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# Server. Tells every peer first, so they know why the carrier changes.
func _struggle_free() -> void:
	if carrier == null:
		return
	broke_free.emit()
	if NetworkHandler.using_multiplayer:
		_receive_broke_free.rpc()
	set_carrier(null)

# Server.
func _give_up() -> void:
	if is_down():
		_bleed_out()

# Server.
func _bleed_out() -> void:
	if _has_bled_out:
		return
	_has_bled_out = true
	set_carrier(null)
	_send(state, 0.0, false, null)
	bled_out.emit()

# Server. Damage at 0 health comes off the bleed.
func _on_hit_at_zero(amount: int) -> void:
	if !is_down():
		return
	var left := maxf(bleed - amount, 0.0)
	_send(state, left, is_paused, carrier)
	if left <= 0.0:
		_bleed_out()

# Every peer. The death is over, so is the knock.
func _on_respawned() -> void:
	_has_bled_out = false
	_apply(State.UP, 0.0, false, null, Vector3.INF)

# Server. In front of the carrier, but not through a wall.
func _get_put_down_position(from: Player) -> Vector3:
	var start := from.global_position + Vector3.UP * 1.0
	var forward := from.global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var end := start + forward * put_down_distance
	var query := PhysicsRayQueryParameters3D.create(start, end, 1, [from.get_rid(), parent.get_rid()])
	var hit := parent.get_world_3d().direct_space_state.intersect_ray(query)
	if !hit.is_empty():
		end = (hit["position"] as Vector3) - forward * 0.6
	return end

# Server.
func _send(new_state: State, new_bleed: float, paused: bool, new_carrier: Player, put_down_at: Vector3 = Vector3.INF) -> void:
	_apply(new_state, new_bleed, paused, new_carrier, put_down_at)
	if NetworkHandler.using_multiplayer:
		_receive.rpc(new_state, new_bleed, paused, _carrier_id(new_carrier), put_down_at)

func _carrier_id(player: Player) -> int:
	return player.get_multiplayer_authority() if is_instance_valid(player) else 0

# Other peers. Sends the whole state, so the next event fixes a lost packet.
# any_peer, because a player's nodes belong to its owner and not to the server.
@rpc("any_peer", "call_remote", "reliable")
func _receive(new_state: State, new_bleed: float, paused: bool, carrier_id: int, put_down_at: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	var new_carrier: Player = null
	if carrier_id != 0:
		new_carrier = parent.get_parent().get_node_or_null(str(carrier_id)) as Player
	_apply(new_state, new_bleed, paused, new_carrier, put_down_at)

# Every peer.
func _apply(new_state: State, new_bleed: float, paused: bool, new_carrier: Player, put_down_at: Vector3) -> void:
	bleed = new_bleed
	is_paused = paused
	if new_carrier != carrier:
		carrier = new_carrier
		# Only the owner moves its body.
		if carrier == null and parent.is_local and put_down_at.is_finite():
			parent.global_position = put_down_at
			parent.velocity = Vector3.ZERO
		carrier_changed.emit(carrier)
	if new_state != state:
		if new_state == State.GETTING_UP:
			_get_up_left = get_up_time
		_set_state(new_state)
	bleed_changed.emit(bleed, is_paused)

func _set_state(new_state: State) -> void:
	var old_state := state
	state = new_state
	parent.is_knocked = state != State.UP
	state_changed.emit(state)
	if !parent.is_local:
		return
	if state == State.DOWN:
		Events.local_player_knocked.emit()
	elif state == State.UP and old_state == State.GETTING_UP and !parent.is_dead:
		Events.local_player_revived.emit()

# Server. Only the player's owner may give up or struggle.
@rpc("any_peer", "call_remote", "reliable")
func _request_give_up() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == parent.get_multiplayer_authority():
		_give_up()

@rpc("any_peer", "call_remote", "reliable")
func _request_struggle() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == parent.get_multiplayer_authority():
		_struggle_free()

# Other peers. Reliable, so it comes before the carrier change that follows it.
@rpc("any_peer", "call_remote", "reliable")
func _receive_broke_free() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		broke_free.emit()
