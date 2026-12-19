class_name ToolComponent extends Node
## Uses the held tool, or bare hands, while attack is held down.
## Owning peer: reads the input, plays its own swing at once and asks the server.
## Server: checks every swing, then sends one RPC per swing to the other peers.
## Other peers: only play the swing.

## Server and singleplayer only. Emitted once for every accepted swing. Connect
## here to make swings hit things (trees, stone, enemies).
signal tool_used(tool: ToolData)
## Owning peer only. Emitted when a swing starts, before the server has seen it.
signal swing_started(tool: ToolData)

@export var parent: Player
@export var inventory: InventoryComponent
@export var held_item: HeldItemComponent
@export var animation: AnimationComponent
@export var view_motion: ViewMotionComponent
@export var body_turn: BodyTurnComponent
## Used with empty hands or while holding something that is not a tool.
@export var unarmed: ToolData
## Pause after switching items. Longer than the sync interval (0.05 s), so the
## server knows the new item before its first swing arrives.
@export var equip_delay: float = 0.2
## Your own swings are this much quieter than other players'.
@export var local_volume_db: float = -3.0
## Where the swing sound plays, above the player's feet, in metres.
@export var swing_height: float = 1.5

# Owning peer.
var _cooldown_left: float = 0.0
var _used_slot: int = -1
var _used_item: ItemData = null
# Server. Earliest time (seconds) the next swing is due.
var _next_use_time: float = 0.0

func _ready() -> void:
	if !parent or !inventory or !held_item or !animation or !view_motion or !body_turn or !unarmed:
		push_error("tool component is missing a reference")
		set_process(false)
		return
	set_process(parent.is_local)
	if parent.is_local:
		held_item.held_item_changed.connect(_on_held_item_changed)

# Owning peer only.
func _process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _cooldown_left > 0.0 or !Input.is_action_pressed("attack") or !_can_use():
		return
	_use_tool()

static func find_in(node: Node) -> ToolComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ToolComponent:
			return child as ToolComponent
	return null

## The tool in hand, or unarmed. Works on every peer.
func get_tool() -> ToolData:
	var item := held_item.get_held_item()
	return item.tool_data if item and item.tool_data else unarmed

## Server and singleplayer. Wears down the tool used for the last swing. Call it
## when a swing hit something; swinging at air is free.
func wear_tool(amount: int = 1) -> void:
	if parent.is_local:
		_wear_used_item(amount)
	elif NetworkHandler.using_multiplayer and multiplayer.is_server():
		_apply_wear.rpc_id(parent.get_multiplayer_authority(), amount)

## Every peer. False with empty hands or an item that is not a tool.
func has_tool() -> bool:
	return get_tool().tool_type != ToolData.ToolType.HAND

## Every peer. With food in hand the block key eats.
func has_food() -> bool:
	var item := held_item.get_held_item()
	return item != null and item.food_data != null

## Owning peer only. A swing is still playing, or the item was just switched.
func is_busy() -> bool:
	return _cooldown_left > 0.0

## Owning peer only. Wears the tool in hand, for a hit it blocked.
func wear_held_tool(amount: int = 1) -> void:
	if parent.is_local and has_tool():
		inventory.wear_item(inventory.selected_hotbar_index, amount)

# The mouse is only captured during play, so menus and the inventory block swings.
func _can_use() -> bool:
	return !parent.is_inventory_open and parent.can_swing() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func _use_tool() -> void:
	var tool := get_tool()
	_cooldown_left = tool.use_cooldown
	_used_slot = inventory.selected_hotbar_index
	_used_item = held_item.get_held_item()
	_play_swing(tool)
	swing_started.emit(tool)
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_use.rpc_id(1)
	else:
		_accept_use(tool)

# Server and singleplayer.
func _accept_use(tool: ToolData) -> void:
	if NetworkHandler.using_multiplayer:
		for id: int in multiplayer.get_peers():
			if id != parent.get_multiplayer_authority():
				_show_use.rpc_id(id)
	tool_used.emit(tool)

func _play_swing(tool: ToolData) -> void:
	var punch := tool.tool_type == ToolData.ToolType.HAND
	# The attack animation bends the head into the first-person camera, so the
	# local player only sees the held item swing. Punching shows the own arm.
	if punch or !parent.is_local:
		animation.play_swing(tool.use_cooldown, punch)
	held_item.play_swing(tool.use_cooldown, punch)
	view_motion.play_swing(tool.use_cooldown, punch)
	body_turn.face_look(tool.use_cooldown)
	OneShotSound.play_at(tool.swing_sound, parent, parent.global_position + Vector3.UP * swing_height,
		local_volume_db if parent.is_local else 0.0)

func _wear_used_item(amount: int) -> void:
	if _used_slot < 0 or _used_slot >= inventory.slots.size():
		return
	# The item may have been moved or dropped since the swing.
	if _used_item and inventory.slots[_used_slot].item_data == _used_item:
		inventory.wear_item(_used_slot, amount)

func _on_held_item_changed() -> void:
	_cooldown_left = maxf(_cooldown_left, equip_delay)

# Server. One swing may come early, because lag can bunch two requests together,
# but on average nobody swings faster than the tool's cooldown.
@rpc("any_peer", "call_remote", "reliable")
func _request_use() -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != parent.get_multiplayer_authority():
		return
	# A guard is no reason to refuse: BlockComponent lowers it for the swing.
	if !parent.can_use_tools() or parent.is_staggered:
		return
	var tool := get_tool()
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next_use_time - tool.use_cooldown:
		return
	_next_use_time = maxf(now, _next_use_time) + tool.use_cooldown
	_play_swing(tool)
	_accept_use(tool)

# Other clients. Visual only, so a lost packet just skips one swing.
@rpc("any_peer", "call_remote", "unreliable")
func _show_use() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_play_swing(get_tool())

# Client that owns this player.
@rpc("any_peer", "call_remote", "reliable")
func _apply_wear(amount: int) -> void:
	if multiplayer.get_remote_sender_id() == 1 and parent.is_local:
		_wear_used_item(amount)
