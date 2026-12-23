class_name CampfireUseComponent extends Node
## Lets the player use a campfire with the interact key: hang raw food, take it
## off, add fuel and build the stand. What the key does depends on the item in hand.
## Owning peer: picks the action. Server: checks what the player has and how far
## away it is, then does it and takes or gives the items.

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
@export var inventory_sync: InventorySyncComponent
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
	if !parent or !inventory or !inventory_sync or !held_item or !raycast or !stand_build:
		push_error("campfire use component is missing a reference")
		return
	inventory_sync.register(&"campfire", [TYPE_NODE_PATH, TYPE_INT, TYPE_INT, TYPE_STRING], _predict_use, _perform_use)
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
	return ComponentFinder.find(node, CampfireUseComponent) as CampfireUseComponent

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

# Owning peer. taken tells the server which food to take off the stand.
func _use(action: Action) -> void:
	if action == Action.NONE:
		return
	var taken := _cooking.get_takeable() if action == Action.TAKE else null
	if taken and inventory.get_available_space_for(taken) <= 0:
		return
	inventory_sync.request(&"campfire", [target.get_path(), action, inventory.selected_hotbar_index,
		taken.resource_path if taken else ""])

func _predict_use(_path: NodePath, action: Action, slot: int, _taken_path: String) -> bool:
	match action:
		Action.FUEL, Action.HANG:
			return inventory.remove_at(slot)
		Action.STAND:
			return inventory.take_items(stand_build.costs)
	return action == Action.TAKE

# Server and singleplayer.
func _perform_use(path: NodePath, action: Action, slot: int, taken_path: String) -> bool:
	var campfire := get_node_or_null(path) as Structure
	if campfire == null or campfire.is_queued_for_deletion() or !parent.has_free_hands():
		return false
	if parent.global_position.distance_to(campfire.global_position) > server_reach:
		return false
	var fuel := FuelComponent.find_in(campfire)
	var stand := CampfireStandComponent.find_in(campfire)
	var cooking := CookingComponent.find_in(campfire)
	if !fuel or !stand or !cooking:
		return false
	var item := inventory.get_item_at(slot)
	match action:
		Action.FUEL:
			return item != null and item == fuel.fuel_item and fuel.add() and inventory.remove_at(slot)
		Action.STAND:
			return inventory.has_items(stand_build.costs) and stand.build() and inventory.take_items(stand_build.costs)
		Action.HANG:
			return item != null and stand.is_built and cooking.hang(item) and inventory.remove_at(slot)
		Action.TAKE:
			return _take_food(cooking, taken_path)
	return false

func _take_food(cooking: CookingComponent, item_path: String) -> bool:
	for item: ItemData in cooking.slots:
		if item and item.resource_path == item_path:
			return inventory.get_available_space_for(item) > 0 and cooking.take(item) and inventory.add_item(item) == 0
	return false
