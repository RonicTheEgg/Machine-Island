class_name CampfireUseComponent extends Node
## Lets the player use a campfire with the interact key: hang raw food, take it
## off, add fuel and build the stand. What the key does depends on the item in hand.
## Owning peer: picks the action, and takes what it costs out of the inventory.
## Server: checks who asks and how far away, then does it, or gives the items back.

enum Action {
	NONE,
	FUEL,
	STAND,
	HANG,
	TAKE,
}

## Holding the key longer than this is no tap any more, in seconds.
const _TAP_TIME: float = 0.3

@export var parent: Player
@export var inventory: InventoryComponent
@export var held_item: HeldItemComponent
@export var raycast: RayCast3D
## What the stand costs.
@export var stand_build: BuildData
## How long the key is held to build the stand.
@export_range(0.3, 10.0, 0.1, "suffix:s") var stand_time: float = 1.5
## Distance the server accepts, from the player's feet: the raycast's 4 m plus
## some for lag.
@export var server_reach: float = 7.0

## Local player. The campfire being looked at, or null.
var target: Structure = null
## Local player. What the key does, for the reticle.
var prompt: String = ""
## Local player. The prompt is only a hint, the key does nothing.
var is_hint: bool = true
## Local player. How far along building the stand is, 0 to 1.
var progress: float = 0.0

var _fuel: FuelComponent = null
var _stand: CampfireStandComponent = null
var _cooking: CookingComponent = null
# What a tap does, and whether holding builds the stand.
var _tap: Action = Action.NONE
var _can_hold: bool = false
var _is_holding: bool = false
var _hold_time: float = 0.0

func _ready() -> void:
	set_process(false)
	if !parent or !inventory or !held_item or !raycast or !stand_build:
		push_error("campfire use component is missing a reference")
		return
	set_process(parent.is_local)

# Owning peer.
func _process(delta: float) -> void:
	var looked_at := _find_target()
	if looked_at != target:
		target = looked_at
		_fuel = FuelComponent.find_in(target)
		_stand = CampfireStandComponent.find_in(target)
		_cooking = CookingComponent.find_in(target)
		_stop_holding()
	if target == null:
		return
	_choose()
	if Input.is_action_just_pressed("interact"):
		if !_can_hold:
			_use(_tap)
			return
		_is_holding = true
	if !_is_holding:
		return
	if !_can_hold:
		_stop_holding()
	elif !Input.is_action_pressed("interact"):
		var was_tap := _hold_time < _TAP_TIME
		_stop_holding()
		if was_tap:
			_use(_tap)
	else:
		_hold_time += delta
		progress = clampf(inverse_lerp(_TAP_TIME, stand_time, _hold_time), 0.0, 1.0)
		if _hold_time >= stand_time:
			_stop_holding()
			_use(Action.STAND)

static func find_in(node: Node) -> CampfireUseComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is CampfireUseComponent:
			return child as CampfireUseComponent
	return null

func _stop_holding() -> void:
	_is_holding = false
	_hold_time = 0.0
	progress = 0.0

func _find_target() -> Structure:
	if parent.is_inventory_open or parent.is_placing or !parent.has_free_hands() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return null
	var structure := raycast.get_collider() as Structure
	if structure == null or structure == target:
		return structure
	return structure if FuelComponent.find_in(structure) else null

# What the key does with the item in hand, and the words for it.
func _choose() -> void:
	var item := held_item.get_held_item()
	_tap = Action.NONE
	_can_hold = false
	is_hint = false
	if _stand.is_built and _cooking.can_hang(item):
		_tap = Action.HANG
		prompt = "Hang %s" % item.item_name
		return
	if item and item == _fuel.fuel_item:
		_can_hold = !_stand.is_built and inventory.has_items(stand_build.costs)
		if _fuel.has_room():
			_tap = Action.FUEL
		if _tap == Action.FUEL:
			prompt = "Add fuel, hold to build a stand" if _can_hold else "Add fuel (%s)" % _get_fuel_text()
			return
		if _can_hold:
			prompt = "Hold to build a stand"
			return
	var ready_item := _cooking.get_takeable()
	if ready_item:
		_tap = Action.TAKE
		prompt = "Take %s" % ready_item.item_name
		return
	is_hint = true
	if !_fuel.is_lit():
		prompt = "Burnt out, needs a %s" % _fuel.fuel_item.item_name
	elif !_stand.is_built:
		prompt = "A stand to cook on takes %s" % stand_build.get_cost_text()
	else:
		prompt = "Burning, %s" % _get_fuel_text()

func _get_fuel_text() -> String:
	var seconds := ceili(_fuel.time_left)
	return "%d:%02d left" % [floori(seconds / 60.0), seconds % 60]

# Owning peer. Pays first, so a fast second press can't use the same items.
func _use(action: Action) -> void:
	var item := held_item.get_held_item()
	match action:
		Action.NONE:
			return
		Action.FUEL, Action.HANG:
			inventory.remove_at(inventory.selected_hotbar_index)
		Action.STAND:
			if !inventory.take_items(stand_build.costs):
				return
		Action.TAKE:
			item = _cooking.get_takeable()
			if inventory.get_available_space_for(item) <= 0:
				return
	var item_path := item.resource_path if item else ""
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_use.rpc_id(1, target.get_path(), action, item_path)
	elif _do(target, action, item):
		if action == Action.TAKE:
			inventory.add_or_drop(item, 1)
	else:
		_give_back(action, item)

# Owning peer.
func _give_back(action: Action, item: ItemData) -> void:
	if action == Action.STAND:
		for cost: ItemCost in stand_build.costs:
			inventory.add_or_drop(cost.item, cost.amount)
	elif action != Action.TAKE and item:
		inventory.add_or_drop(item, 1)

# Server and singleplayer. False if it didn't work.
func _do(campfire: Structure, action: Action, item: ItemData) -> bool:
	if campfire == null or campfire.is_queued_for_deletion() or !parent.has_free_hands():
		return false
	if parent.global_position.distance_to(campfire.global_position) > server_reach:
		return false
	var fuel := FuelComponent.find_in(campfire)
	var stand := CampfireStandComponent.find_in(campfire)
	var cooking := CookingComponent.find_in(campfire)
	if !fuel or !stand or !cooking:
		return false
	match action:
		Action.FUEL:
			return item == fuel.fuel_item and fuel.add()
		Action.STAND:
			return stand.build()
		Action.HANG:
			return stand.is_built and cooking.hang(item)
		Action.TAKE:
			return cooking.take(item)
	return false

# Server. Only the player's owner may use things with it.
@rpc("any_peer", "call_remote", "reliable")
func _request_use(path: NodePath, action: Action, item_path: String) -> void:
	if !multiplayer.is_server() or multiplayer.get_remote_sender_id() != parent.get_multiplayer_authority():
		return
	var item := load(item_path) as ItemData if ResourceLoader.exists(item_path) else null
	var worked := _do(get_node_or_null(path) as Structure, action, item)
	if !worked or action == Action.TAKE:
		_receive_result.rpc_id(multiplayer.get_remote_sender_id(), action, item_path, worked)

# Owning client. The food it took, or what it paid for something that failed.
@rpc("any_peer", "call_remote", "reliable")
func _receive_result(action: Action, item_path: String, worked: bool) -> void:
	if multiplayer.get_remote_sender_id() != 1 or !parent.is_local:
		return
	var item := load(item_path) as ItemData if ResourceLoader.exists(item_path) else null
	if !worked:
		_give_back(action, item)
	elif item:
		inventory.add_or_drop(item, 1)
