class_name InventorySyncComponent extends Node
## Carries out what a player does with its items on the server's inventory.
## Components register actions here and the owner requests them.
## Owning client: shows an action at once, sends it and keeps it until the server
## has answered. Every answer starts over from the server's inventory and repeats
## the actions that are still on their way, so a refused one undoes itself.
## Server: does the actions in order, once each, and sends the slots that changed.
## Both sides number what they send, so whatever the relay loses is sent again.

@export var parent: Player
@export var inventory: InventoryComponent
## Shortest time between two answers of the server.
@export_range(0.02, 1.0, 0.01, "suffix:s") var send_interval: float = 0.05
## The owner sends its actions again without an answer for this long. Twice as
## long after every try, up to max_retry_time.
@export_range(0.2, 10.0, 0.1, "suffix:s") var retry_time: float = 1.5
@export_range(0.2, 30.0, 0.1, "suffix:s") var max_retry_time: float = 6.0

# Actions sent in one packet when they are sent again.
const _MAX_ACTIONS: int = 16
# After its last answer the server repeats the answer's number this often, so the
# owner notices if that one got lost.
const _CHECKS: int = 3
const _CHECK_INTERVAL: float = 1.0
# Least time between two requests to send lost actions again, in seconds.
const _RESEND_INTERVAL: float = 0.3

var _actions: Dictionary[StringName, Action] = {}
# The server's inventory as the owner knows it, in the order of get_stacks().
var _known: Array[InventorySlot] = []
# Server: number of the last answer sent. Owner: of the last one received.
var _sequence: int = 0
# Owner.
var _pending: Array[Array] = []
var _last_requested: int = 0
var _retry_left: float = 0.0
var _retry_wait: float = 0.0
var _needs_state: bool = false
var _state_left: float = 0.0
# Server.
var _last_done: int = 0
var _is_followed: bool = false
var _is_dirty: bool = false
var _send_left: float = 0.0
var _checks_left: int = 0
var _check_left: float = 0.0
var _next_resend: float = 0.0

func _ready() -> void:
	set_process(false)
	if !parent or !inventory:
		push_error("inventory sync component is missing a reference")
		return
	if !NetworkHandler.using_multiplayer or parent.is_local == multiplayer.is_server():
		return
	for i: int in inventory.hotbar_slot_count + inventory.inventory_slot_count + 1:
		_known.append(InventorySlot.new())
	if parent.is_local:
		_ask_for_state()
	else:
		inventory.inventory_changed.connect(_mark_dirty)
		inventory.item_broke.connect(_on_item_broke)

# Owning client and server, only while there is something to send or wait for.
func _process(delta: float) -> void:
	if parent.is_local:
		_wait_for_server(delta)
	else:
		_answer_owner(delta)

static func find_in(node: Node) -> InventorySyncComponent:
	return ComponentFinder.find(node, InventorySyncComponent) as InventorySyncComponent

## Every peer, in _ready(). Both callables take the arguments of the request and
## return whether it worked.
## predict: owning client. Changes only the inventory, the way success would. It
## runs again after every answer of the server, so no sounds and no signals.
## perform: server and singleplayer. Checks everything, then changes the
## inventory and the world. If it returns false it must not have changed anything.
## types: Variant.Type of every argument; the server refuses anything else.
func register(action: StringName, types: Array[int], predict: Callable, perform: Callable) -> void:
	_actions[action] = Action.new(types, predict, perform)

## Owning peer. Returns false if it doesn't work, as far as this peer knows.
func request(action: StringName, arguments: Array = []) -> bool:
	if !parent.is_local or !_actions.has(action):
		return false
	if !NetworkHandler.using_multiplayer or multiplayer.is_server():
		return _run(_actions[action].perform, arguments)
	if !_run(_actions[action].predict, arguments):
		return false
	if _pending.is_empty():
		_retry_wait = retry_time
		_retry_left = retry_time
	_last_requested += 1
	_pending.append([action, arguments])
	_receive_actions.rpc_id(1, _last_requested, [[action, arguments]])
	set_process(true)
	return true

# One inventory_changed at the end, however many slots change.
func _run(what: Callable, arguments: Array) -> bool:
	inventory.begin_changes()
	var worked: bool = what.callv(arguments)
	inventory.end_changes()
	return worked

# --- Owning client ---

func _wait_for_server(delta: float) -> void:
	if _needs_state:
		_state_left -= delta
		if _state_left <= 0.0:
			_ask_for_state()
	if !_pending.is_empty():
		_retry_left -= delta
		if _retry_left <= 0.0:
			_retry_wait = minf(_retry_wait * 2.0, max_retry_time)
			_retry_left = _retry_wait
			_send_pending()
	set_process(_needs_state or !_pending.is_empty())

func _send_pending() -> void:
	var first := _last_requested - _pending.size() + 1
	for i: int in range(0, _pending.size(), _MAX_ACTIONS):
		_receive_actions.rpc_id(1, first + i, _pending.slice(i, i + _MAX_ACTIONS))

func _ask_for_state() -> void:
	_needs_state = true
	_state_left = retry_time
	set_process(true)
	_request_state.rpc_id(1)

# --- Server ---

func _mark_dirty() -> void:
	if _is_followed:
		_is_dirty = true
		set_process(true)

func _answer_owner(delta: float) -> void:
	# The owner just left the game.
	if parent.is_queued_for_deletion():
		return
	_send_left -= delta
	if _is_dirty:
		if _send_left <= 0.0:
			_send_changes(false)
		return
	if _checks_left <= 0:
		set_process(false)
		return
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = _CHECK_INTERVAL
		_checks_left -= 1
		_check_sequence.rpc_id(parent.get_multiplayer_authority(), _sequence)

func _send_changes(is_everything: bool) -> void:
	_is_dirty = false
	_send_left = send_interval
	_checks_left = _CHECKS
	_check_left = _CHECK_INTERVAL
	_sequence += 1
	var stacks := inventory.get_stacks()
	var changes := StreamPeerBuffer.new()
	for i: int in stacks.size():
		if is_everything or !stacks[i].is_same(_known[i]):
			_known[i].copy_from(stacks[i])
			_write_stack(changes, i, stacks[i])
	_receive_changes.rpc_id(parent.get_multiplayer_authority(), _sequence, _last_done, is_everything, changes.data_array)

# 3 bytes for an empty slot, 13 for a full one.
func _write_stack(to: StreamPeerBuffer, index: int, stack: InventorySlot) -> void:
	to.put_u8(index)
	to.put_u16(0 if stack.is_empty() else stack.quantity)
	if !stack.is_empty():
		to.put_64(ResourceLoader.get_resource_uid(stack.item_data.resource_path))
		to.put_u16(stack.durability)

func _do_action(entry: Variant) -> void:
	if entry is not Array or (entry as Array).size() != 2:
		return
	var parts := entry as Array
	if parts[0] is not StringName or parts[1] is not Array or !_actions.has(parts[0]):
		return
	var action := _actions[parts[0]]
	if action.accepts(parts[1] as Array):
		_run(action.perform, parts[1] as Array)

func _on_item_broke(item: ItemData) -> void:
	_receive_item_broke.rpc_id(parent.get_multiplayer_authority(), item.resource_path)

func _is_from_owner() -> bool:
	return multiplayer.is_server() and multiplayer.get_remote_sender_id() == parent.get_multiplayer_authority()

func _is_from_server() -> bool:
	return parent.is_local and multiplayer.get_remote_sender_id() == 1

# --- RPCs ---
# any_peer, because a player's nodes belong to its owner and not to the server.

# Server. first is the number of the first action.
@rpc("any_peer", "call_remote", "reliable")
func _receive_actions(first: int, entries: Array) -> void:
	if !_is_from_owner():
		return
	if first > _last_done + 1:
		# Some before these got lost. Order matters, so all of them come again.
		var now := Time.get_ticks_msec() / 1000.0
		if now >= _next_resend:
			_next_resend = now + _RESEND_INTERVAL
			_request_pending.rpc_id(multiplayer.get_remote_sender_id())
		return
	for i: int in entries.size():
		if first + i == _last_done + 1:
			_last_done += 1
			_do_action(entries[i])
	# Answered in any case: a refused action changed nothing here.
	_mark_dirty()

# Server. For an owner that just spawned or missed an answer.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if _is_from_owner():
		_is_followed = true
		_send_changes(true)
		set_process(true)

# Owning client.
@rpc("any_peer", "call_remote", "reliable")
func _request_pending() -> void:
	if _is_from_server():
		_send_pending()

# Owning client.
@rpc("any_peer", "call_remote", "reliable")
func _receive_changes(sequence: int, last_done: int, is_everything: bool, data: PackedByteArray) -> void:
	if !_is_from_server():
		return
	if !is_everything and (_needs_state or sequence != _sequence + 1):
		if !_needs_state:
			_ask_for_state()
		return
	_needs_state = false
	_sequence = sequence
	var changes := StreamPeerBuffer.new()
	changes.data_array = data
	while changes.get_available_bytes() > 0:
		var stack := _known[changes.get_u8()]
		stack.clear()
		var quantity := changes.get_u16()
		if quantity > 0:
			stack.item_data = load(ResourceUID.id_to_text(changes.get_64())) as ItemData
			stack.quantity = quantity
			stack.durability = changes.get_u16()
	var still_pending := clampi(_last_requested - last_done, 0, _pending.size())
	if still_pending < _pending.size():
		_pending = _pending.slice(_pending.size() - still_pending)
		_retry_wait = retry_time
		_retry_left = retry_time
	inventory.begin_changes()
	inventory.set_stacks(_known)
	for entry: Array in _pending:
		_actions[entry[0]].predict.callv(entry[1])
	inventory.end_changes()

# Owning client. Unreliable, so it costs nothing that matters.
@rpc("any_peer", "call_remote", "unreliable")
func _check_sequence(sequence: int) -> void:
	if _is_from_server() and sequence > _sequence and !_needs_state:
		_ask_for_state()

# Owning client. Only for the sound, so a lost packet skips one.
@rpc("any_peer", "call_remote", "unreliable")
func _receive_item_broke(item_path: String) -> void:
	if _is_from_server():
		inventory.item_broke.emit(load(item_path) as ItemData)

class Action extends RefCounted:
	var types: Array[int]
	var predict: Callable
	var perform: Callable

	func _init(new_types: Array[int], new_predict: Callable, new_perform: Callable) -> void:
		types = new_types
		predict = new_predict
		perform = new_perform

	func accepts(arguments: Array) -> bool:
		if arguments.size() != types.size():
			return false
		for i: int in types.size():
			if typeof(arguments[i]) != types[i]:
				return false
		return true
