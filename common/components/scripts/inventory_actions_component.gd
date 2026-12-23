class_name InventoryActionsComponent extends Node
## What a player can do with its inventory alone: move stacks, drop items and
## choose the hotbar slot. Owning peer: asks through InventorySyncComponent.
## Server: checks it and spawns what is dropped.

## Emitted for the local player when it throws items out of the inventory.
signal item_dropped(item: ItemData)

@export var parent: Player
@export var inventory: InventoryComponent
@export var inventory_sync: InventorySyncComponent
@export var drop_origin: Node3D
@export var drop_distance: float = 1.2
@export var throw_force: float = 4.5
@export_group("Limits of the server")
## How far from the player an item can appear. Further off it appears at the player.
@export_range(1.0, 30.0, 0.5, "suffix:m") var max_drop_distance: float = 8.0
@export var max_throw_speed: float = 12.0
## Drops per second a player gets for long. Every one is sent to every player.
@export var drop_rate: float = 20.0
## Drops that can come at once on top, because lag bunches them together.
@export var drop_burst: float = 30.0

# Server.
var _drops_left: float = 0.0
var _last_drop_time: float = 0.0

func _ready() -> void:
	if !parent or !inventory or !inventory_sync or !drop_origin:
		push_error("inventory actions component is missing a reference")
		return
	_drops_left = drop_burst
	var slot: Array[int] = [TYPE_INT]
	inventory_sync.register(&"left", slot, inventory.click_left, inventory.click_left)
	inventory_sync.register(&"right", slot, inventory.click_right, inventory.click_right)
	inventory_sync.register(&"one", slot, inventory.place_one, inventory.place_one)
	inventory_sync.register(&"gather", slot, inventory.gather, inventory.gather)
	inventory_sync.register(&"select", slot, _predict_select, _perform_select)
	inventory_sync.register(&"drop", [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3], _predict_drop, _perform_drop)
	inventory_sync.register(&"back", [TYPE_VECTOR3, TYPE_VECTOR3], _predict_put_back, _perform_put_back)
	if parent.is_local and NetworkHandler.using_multiplayer and !multiplayer.is_server():
		inventory.hotbar_selection_changed.connect(_on_hotbar_selection_changed)

static func find_in(node: Node) -> InventoryActionsComponent:
	return ComponentFinder.find(node, InventoryActionsComponent) as InventoryActionsComponent

# --- Local player ---

func click_left(index: int) -> bool:
	return inventory_sync.request(&"left", [index])

func click_right(index: int) -> bool:
	return inventory_sync.request(&"right", [index])

func place_one(index: int) -> bool:
	return inventory_sync.request(&"one", [index])

func gather(index: int) -> bool:
	return inventory_sync.request(&"gather", [index])

## Drops from a slot or from InventoryComponent.CURSOR. A negative amount is the
## whole stack.
func drop(index: int, amount: int = 1) -> bool:
	var slot := inventory.get_slot(index)
	if slot == null or slot.is_empty():
		return false
	var data := slot.item_data
	if data.world_scene_path.is_empty():
		push_warning("Cannot drop item without world_scene_path assigned: ", data.item_name)
		return false
	amount = slot.quantity if amount < 0 else mini(amount, slot.quantity)
	if !inventory_sync.request(&"drop", [index, amount, _get_drop_position(), _get_throw()]):
		return false
	item_dropped.emit(data)
	return true

## Puts the cursor's stack back into the slots, and drops what doesn't fit.
func put_cursor_back() -> void:
	inventory_sync.request(&"back", [_get_drop_position(), _get_throw()])

func _get_forward() -> Vector3:
	return -drop_origin.global_basis.z

func _get_drop_position() -> Vector3:
	return drop_origin.global_position + _get_forward() * drop_distance

func _get_throw() -> Vector3:
	return _get_forward() * throw_force + Vector3.UP * 2.0

func _on_hotbar_selection_changed(index: int) -> void:
	inventory_sync.request(&"select", [index])

# --- Actions ---

# The choice is the owner's alone, so it is never corrected.
func _predict_select(_index: int) -> bool:
	return true

func _perform_select(index: int) -> bool:
	inventory.select_hotbar_slot(index)
	return true

func _predict_drop(index: int, amount: int, _at: Vector3, _velocity: Vector3) -> bool:
	return inventory.remove_at(index, amount)

func _perform_drop(index: int, amount: int, at: Vector3, velocity: Vector3) -> bool:
	var slot := inventory.get_slot(index)
	if parent.is_dead or parent.is_knocked or slot == null or slot.is_empty():
		return false
	if amount <= 0 or slot.quantity < amount or !_can_drop_now():
		return false
	if !_spawn(slot, amount, at, velocity):
		return false
	return inventory.remove_at(index, amount)

func _predict_put_back(_at: Vector3, _velocity: Vector3) -> bool:
	if !inventory.put_cursor_back():
		return false
	inventory.remove_at(InventoryComponent.CURSOR, inventory.held_slot.quantity)
	return true

func _perform_put_back(at: Vector3, velocity: Vector3) -> bool:
	if !inventory.put_cursor_back():
		return false
	var left := inventory.held_slot
	if !left.is_empty() and _spawn(left, left.quantity, at, velocity):
		inventory.remove_at(InventoryComponent.CURSOR, left.quantity)
	return true

# --- Server and singleplayer ---

func _can_drop_now() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	_drops_left = minf(_drops_left + (now - _last_drop_time) * drop_rate, drop_burst)
	_last_drop_time = now
	if _drops_left < 1.0:
		return false
	_drops_left -= 1.0
	return true

func _spawn(slot: InventorySlot, amount: int, at: Vector3, velocity: Vector3) -> bool:
	if slot.item_data.world_scene_path.is_empty() or !parent.entity_spawner:
		return false
	if !at.is_finite() or at.distance_to(parent.global_position) > max_drop_distance:
		at = parent.global_position + Vector3.UP * 1.5
	velocity = velocity.limit_length(max_throw_speed) if velocity.is_finite() else Vector3.ZERO
	return parent.entity_spawner.spawn_dropped_item(slot.item_data.world_scene_path, at, velocity, amount, slot.durability) != null
