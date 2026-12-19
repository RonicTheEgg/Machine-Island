class_name BlockComponent extends Node
## Blocks and parries melee hits with the block key. Pressing it opens a short
## parry window; holding it keeps a guard up, a quick tap only tries to parry.
## Owning peer: reads the key and pays with its own stamina.
## Server: times the parry window and decides what every hit does.
## Other peers: follow the state, for the animations and sounds.

## Every peer.
signal state_changed(state: State)
## Every peer. A hit was caught by the guard.
signal hit_blocked
## Every peer. A hit was parried.
signal hit_parried
## Server and singleplayer only. Enemies get staggered by this, players don't.
signal attacker_parried(attacker: Node3D)

enum State {
	DOWN,
	## The key is held: a parry window at first, then a block.
	RAISED,
	## The key was let go inside the parry window, which stays open until its end.
	TAPPED,
	## The guard broke. No blocking and no swinging for a moment.
	STAGGERED,
}

## Extra earliness the server accepts for a new window, because lag can bring
## two key presses closer together, in seconds.
const _REST_SLACK: float = 0.2
## A parry the server reports this soon after the owner already paid for a miss
## was only late, so the owner gets the price back, in seconds.
const _REFUND_TIME: float = 1.0

@export var parent: Player
@export var stamina: StaminaComponent
@export var tool_component: ToolComponent
## The same key carries knocked players, which goes first.
@export var carry: CarryComponent

@export_group("Guard")
## Half the width of the arc in front of the player that the guard covers.
@export_range(0.0, 180.0, 1.0, "suffix:°") var half_angle: float = 70.0
## Stamina a blocked hit costs per point of damage, with a tool.
@export var tool_cost: float = 1.0
## Same, with bare hands or an item that is not a tool.
@export var unarmed_cost: float = 1.5
## Part of the damage that gets through without a tool.
@export_range(0.0, 1.0, 0.05) var unarmed_leak: float = 0.3
## How long a broken guard keeps the player from blocking and swinging.
@export_range(0.0, 10.0, 0.1, "suffix:s") var stagger_time: float = 1.0

@export_group("Parry")
## How long after the key press a hit is parried.
@export_range(0.0, 2.0, 0.05, "suffix:s") var parry_window: float = 0.4
## Rest after a window before the next one, so that pressing the key over and
## over isn't a free permanent parry. Blocking works meanwhile.
@export_range(0.0, 5.0, 0.05, "suffix:s") var parry_rest: float = 0.5
## Stamina a tap costs that parried nothing.
@export var parry_miss_cost: float = 10.0
## Stamina a parry gives back.
@export var parry_reward: float = 15.0
## Damage of the next hit after a parry.
@export var counter_factor: float = 1.5
## How long that hit may take to come.
@export_range(0.0, 10.0, 0.1, "suffix:s") var counter_time: float = 2.0

## Every peer. Read only.
var state: State = State.DOWN

# Seconds since the game started. The owner and the server each keep their own.
var _window_end: float = 0.0
var _next_window: float = 0.0
var _stagger_end: float = 0.0
# Server.
var _counter_end: float = 0.0
# Owning peer.
var _wants_guard: bool = false
var _was_carrying: bool = false
var _has_parried: bool = false
var _miss_paid_at: float = -100.0

func _ready() -> void:
	if !parent or !stamina or !tool_component or !carry:
		push_error("block component is missing a reference")
		set_process(false)
		return
	if _is_server():
		tool_component.tool_used.connect(_on_tool_used)
	else:
		_request_current.rpc_id(1)

func _process(_delta: float) -> void:
	# Every peer ends the stagger by itself, so a lost packet can't make it last.
	if state == State.STAGGERED and _now() >= _stagger_end:
		_show_state(State.DOWN)
	# Knocked, dead, swimming, carrying or reviving.
	if state != State.DOWN and !parent.can_use_tools() and (parent.is_local or _is_server()):
		_drop_guard()
	if parent.is_local:
		_read_key()

static func find_in(node: Node) -> BlockComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is BlockComponent:
			return child as BlockComponent
	return null

## Every peer.
func is_guarding() -> bool:
	return state == State.RAISED or state == State.TAPPED

## Server and singleplayer. Call it before a melee hit does damage. Returns the
## damage that gets through: all of it without a guard or from behind.
func receive_hit(damage: int, attacker: Node3D) -> int:
	if damage <= 0 or !is_guarding() or !_is_in_front(attacker):
		return damage
	if _now() < _window_end:
		_counter_end = _now() + counter_time
		_send_parry()
		attacker_parried.emit(attacker)
		return 0
	var has_tool := tool_component.has_tool()
	_send_block(damage * (tool_cost if has_tool else unarmed_cost))
	return 0 if has_tool else roundi(damage * unarmed_leak)

## Server and singleplayer. What the player's next hit is multiplied by. Asking
## uses the bonus of the last parry up.
func take_counter() -> float:
	var factor := counter_factor if _now() < _counter_end else 1.0
	_counter_end = 0.0
	return factor

# --- Owning peer ---

func _read_key() -> void:
	if Input.is_action_just_pressed("block"):
		_wants_guard = _can_start()
	if !Input.is_action_pressed("block") or _is_input_blocked():
		_wants_guard = false
	_was_carrying = parent.is_carrying

	match state:
		State.DOWN:
			# A press during a swing waits for the end of the swing.
			if _wants_guard and !tool_component.is_busy() and parent.can_use_tools() and stamina.can_spend():
				_has_parried = false
				_change_state(State.RAISED)
		State.RAISED:
			if _is_input_blocked():
				_drop_guard()
			elif !_wants_guard:
				_change_state(State.TAPPED if _now() < _window_end and !_has_parried else State.DOWN)
		State.TAPPED:
			if _now() >= _window_end:
				_miss_paid_at = _now()
				stamina.drain(parry_miss_cost)
				_change_state(State.DOWN)

# The press belongs to carrying when it picks someone up or puts them down, to
# building while the ghost is out, and to eating with food in hand.
func _can_start() -> bool:
	return !_was_carrying and parent.can_use_tools() and !parent.is_placing and !tool_component.has_food() and carry.get_target() == null

func _is_input_blocked() -> bool:
	return parent.is_inventory_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED

# Shows it here at once and tells the server.
func _change_state(new_state: State) -> void:
	if _is_server():
		_send_state(new_state)
	else:
		_show_state(new_state)
		_request_state.rpc_id(1, new_state)

func _pay_for_block(cost: float) -> void:
	stamina.drain(cost)
	tool_component.wear_held_tool()
	if stamina.stamina <= 0.0 and is_guarding():
		_wants_guard = false
		_change_state(State.STAGGERED)

func _take_parry_reward() -> void:
	_has_parried = true
	var refund := parry_miss_cost if _now() - _miss_paid_at < _REFUND_TIME else 0.0
	_miss_paid_at = -100.0
	stamina.recover(parry_reward + refund)
	_next_window = 0.0
	# A tap is done once it worked, so the hands are free to hit back.
	if state == State.TAPPED:
		_change_state(State.DOWN)

# --- Owning peer and server ---

# Both see why the guard has to go, so neither waits for the other.
func _drop_guard() -> void:
	_wants_guard = false
	if _is_server():
		_send_state(State.DOWN)
	else:
		_change_state(State.DOWN)

# --- Server and singleplayer ---

func _is_server() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# The body's yaw is where the player looks. It faces +Z.
func _is_in_front(attacker: Node3D) -> bool:
	var to_attacker := attacker.global_position - parent.global_position
	to_attacker.y = 0.0
	if to_attacker.is_zero_approx():
		return true
	var forward := parent.global_basis.z.slide(Vector3.UP)
	return forward.angle_to(to_attacker) <= deg_to_rad(half_angle)

func _send_state(new_state: State) -> void:
	_show_state(new_state)
	if NetworkHandler.using_multiplayer:
		_receive_state.rpc(new_state)

func _send_block(cost: float) -> void:
	hit_blocked.emit()
	if parent.is_local:
		_pay_for_block(cost)
	if !NetworkHandler.using_multiplayer:
		return
	# The owner has to get it, for the stamina. The rest only see and hear it.
	for id: int in multiplayer.get_peers():
		if id == parent.get_multiplayer_authority():
			_receive_block.rpc_id(id, cost)
		else:
			_show_block.rpc_id(id)

func _send_parry() -> void:
	_next_window = 0.0
	hit_parried.emit()
	if parent.is_local:
		_take_parry_reward()
	if !NetworkHandler.using_multiplayer:
		return
	for id: int in multiplayer.get_peers():
		if id == parent.get_multiplayer_authority():
			_receive_parry.rpc_id(id)
		else:
			_show_parry.rpc_id(id)

# Whoever swings has let go of the guard, also if that packet got lost.
func _on_tool_used(_tool: ToolData) -> void:
	if is_guarding():
		_send_state(State.DOWN)

# --- Every peer ---

func _show_state(new_state: State) -> void:
	if new_state == state:
		return
	if new_state == State.RAISED:
		_open_window()
	elif new_state == State.DOWN:
		_window_end = 0.0
	elif new_state == State.STAGGERED:
		_stagger_end = _now() + stagger_time
	state = new_state
	parent.is_blocking = is_guarding()
	parent.is_staggered = state == State.STAGGERED
	state_changed.emit(state)

func _open_window() -> void:
	var slack := 0.0 if parent.is_local else _REST_SLACK
	if _now() < _next_window - slack:
		_window_end = 0.0
		return
	_window_end = _now() + parry_window
	_next_window = _window_end + parry_rest

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

# --- RPCs ---
# any_peer, because a player's nodes belong to its owner and not to the server.

# Server. Only the player's owner may move its guard.
@rpc("any_peer", "call_remote", "reliable")
func _request_state(new_state: State) -> void:
	if !multiplayer.is_server() or multiplayer.get_remote_sender_id() != parent.get_multiplayer_authority():
		return
	if new_state != State.DOWN and (!parent.can_use_tools() or state == State.STAGGERED):
		_receive_state.rpc_id(multiplayer.get_remote_sender_id(), state)
		return
	_show_state(new_state)
	for id: int in multiplayer.get_peers():
		if id != parent.get_multiplayer_authority():
			_receive_state.rpc_id(id, new_state)

# Server. For a peer that just got this player.
@rpc("any_peer", "call_remote", "reliable")
func _request_current() -> void:
	if multiplayer.is_server() and state != State.DOWN:
		_receive_state.rpc_id(multiplayer.get_remote_sender_id(), state)

# Other peers. The owner only gets it when the server overrules it.
@rpc("any_peer", "call_remote", "reliable")
func _receive_state(new_state: State) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_wants_guard = false
	_show_state(new_state)

# Owning client.
@rpc("any_peer", "call_remote", "reliable")
func _receive_block(cost: float) -> void:
	if multiplayer.get_remote_sender_id() == 1 and parent.is_local:
		hit_blocked.emit()
		_pay_for_block(cost)

# Owning client.
@rpc("any_peer", "call_remote", "reliable")
func _receive_parry() -> void:
	if multiplayer.get_remote_sender_id() == 1 and parent.is_local:
		hit_parried.emit()
		_take_parry_reward()

# Other clients. Only an effect, so a lost packet skips one.
@rpc("any_peer", "call_remote", "unreliable")
func _show_block() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		hit_blocked.emit()

# Other clients. Same.
@rpc("any_peer", "call_remote", "unreliable")
func _show_parry() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		hit_parried.emit()
