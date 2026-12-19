class_name InventoryComponent extends Node

signal inventory_changed
signal hotbar_selection_changed(selected_index: int)
## Emitted for the local player when a tool runs out of durability.
signal item_broke(item: ItemData)
## Emitted for the local player when it throws items out of the inventory.
signal item_dropped(item: ItemData)

@export var parent: Player
@export var hotbar_slot_count: int = 9
@export var inventory_slot_count: int = 27
@export var drop_origin: Node3D
@export var drop_distance: float = 1.2
@export var throw_force: float = 4.5
## Given to the local player when it spawns, hotbar first.
@export var starting_items: Array[ItemData] = []

var slots: Array[InventorySlot] = []
var held_slot: InventorySlot = InventorySlot.new()
var selected_hotbar_index: int = 0

func _ready() -> void:
	if !parent:
		push_error("No parent assigned to inventory component")
		return
	if !parent.is_local:
		return

	var total_slots := hotbar_slot_count + inventory_slot_count
	slots.resize(total_slots)
	for i in range(total_slots):
		slots[i] = InventorySlot.new()
	for item: ItemData in starting_items:
		add_item(item)

func _unhandled_input(event: InputEvent) -> void:
	if !parent or !parent.is_local or parent.is_dead or parent.is_knocked:
		return

	if event.is_action_pressed("drop"):
		if !held_slot.is_empty():
			drop_held_item(1)
		else:
			drop_item(selected_hotbar_index, 1)
		return

	# Allow hotbar slot switching via scroll wheel or number keys (1-9) when inventory is closed
	if parent.is_inventory_open:
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_hotbar_slot(posmod(selected_hotbar_index - 1, hotbar_slot_count))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_hotbar_slot(posmod(selected_hotbar_index + 1, hotbar_slot_count))
	elif event is InputEventKey and event.pressed and !event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var index : int = event.keycode - KEY_1
			if index < hotbar_slot_count:
				select_hotbar_slot(index)

static func find_in(node : Node) -> InventoryComponent:
	if node == null:
		return null
	for child : Node in node.find_children("*", "", true, false):
		if child is InventoryComponent:
			return child as InventoryComponent
	return null

func select_hotbar_slot(index: int) -> void:
	if index < 0 or index >= hotbar_slot_count:
		return
	selected_hotbar_index = index
	hotbar_selection_changed.emit(selected_hotbar_index)

# --- Pickup & Space Queries ---

## Returns how many did not fit. A negative durability means a new item.
func add_item(data: ItemData, amount: int = 1, durability: int = -1) -> int:
	if !parent.is_local or data == null or amount <= 0:
		return amount

	var remaining := amount

	# 1. Fill existing partial stacks (hotbar indices 0..hotbar_slot_count-1 are checked first)
	for slot in slots:
		if !slot.is_empty() and slot.item_data == data and slot.quantity < data.stack_size:
			var space := data.stack_size - slot.quantity
			var to_add := mini(space, remaining)
			slot.quantity += to_add
			remaining -= to_add
			if remaining == 0:
				inventory_changed.emit()
				return 0

	# 2. Fill empty slots (hotbar indices 0..hotbar_slot_count-1 fill before main inventory)
	for slot in slots:
		if slot.is_empty():
			var to_add := mini(data.stack_size, remaining)
			slot.item_data = data
			slot.quantity = to_add
			slot.durability = data.get_max_durability() if durability < 0 else durability
			remaining -= to_add
			if remaining == 0:
				inventory_changed.emit()
				return 0

	if remaining != amount:
		inventory_changed.emit()
	return remaining

func add_or_drop(data: ItemData, amount: int, durability: int = -1) -> void:
	var leftover := add_item(data, amount, durability)
	if leftover > 0:
		_spawn_or_request_drop(data, leftover, durability)

func get_available_space_for(data: ItemData) -> int:
	if !parent.is_local or data == null:
		return 0

	var space := 0
	for slot in slots:
		if slot.is_empty():
			space += data.stack_size
		elif slot.item_data == data and slot.quantity < data.stack_size:
			space += data.stack_size - slot.quantity
	return space

## Local player. True if every cost is in the slots. The cursor doesn't count.
func has_items(costs: Array[ItemCost]) -> bool:
	for cost: ItemCost in costs:
		if count_item(cost.item) < cost.amount:
			return false
	return true

## Local player. Takes all the costs out, or nothing if something is missing.
func take_items(costs: Array[ItemCost]) -> bool:
	if !has_items(costs):
		return false
	for cost: ItemCost in costs:
		var remaining := cost.amount
		for slot: InventorySlot in slots:
			if remaining <= 0:
				break
			if slot.is_empty() or slot.item_data != cost.item:
				continue
			var taken := mini(slot.quantity, remaining)
			remaining -= taken
			slot.quantity -= taken
			if slot.quantity <= 0:
				slot.clear()
	inventory_changed.emit()
	return true

## Local player.
func count_item(data: ItemData) -> int:
	var count := 0
	for slot: InventorySlot in slots:
		if !slot.is_empty() and slot.item_data == data:
			count += slot.quantity
	return count

# --- Cursor Dragging & Slot Clicking ---

func handle_slot_left_click(index: int) -> void:
	if !parent.is_local or index < 0 or index >= slots.size():
		return

	var clicked := slots[index]

	# Not holding anything: pick up the entire stack from the slot
	if held_slot.is_empty():
		if clicked.is_empty():
			return
		held_slot.take_from(clicked, clicked.quantity)
		inventory_changed.emit()
		return

	# Holding an item and clicked an empty slot: place the whole stack
	if clicked.is_empty():
		clicked.take_from(held_slot, held_slot.quantity)
		inventory_changed.emit()
		return

	# Holding the same item type: merge up to stack_size
	if clicked.item_data == held_slot.item_data:
		var space := clicked.item_data.stack_size - clicked.quantity
		if space > 0:
			var to_move := mini(space, held_slot.quantity)
			clicked.quantity += to_move
			held_slot.quantity -= to_move
			if held_slot.quantity <= 0:
				held_slot.clear()
			inventory_changed.emit()
		return

	# Holding a different item type: swap held stack with slot stack
	clicked.swap_with(held_slot)
	inventory_changed.emit()

func handle_slot_right_click(index: int) -> void:
	if !parent.is_local or index < 0 or index >= slots.size():
		return

	var clicked := slots[index]

	# Not holding anything: take half the stack (rounded up) into cursor
	if held_slot.is_empty():
		if clicked.is_empty():
			return
		held_slot.take_from(clicked, ceili(clicked.quantity / 2.0))
		inventory_changed.emit()
		return

	# Holding an item: place 1 item onto empty slot or matching stack
	if clicked.is_empty():
		clicked.take_from(held_slot, 1)
		inventory_changed.emit()
	elif clicked.item_data == held_slot.item_data and clicked.quantity < clicked.item_data.stack_size:
		clicked.quantity += 1
		held_slot.quantity -= 1
		if held_slot.quantity <= 0:
			held_slot.clear()
		inventory_changed.emit()

func return_or_drop_held_item() -> void:
	if !parent.is_local or held_slot.is_empty():
		return
	var leftover := add_item(held_slot.item_data, held_slot.quantity, held_slot.durability)
	if leftover > 0:
		_spawn_or_request_drop(held_slot.item_data, leftover, held_slot.durability)
	held_slot.clear()
	inventory_changed.emit()

# --- Durability ---

## Local player. Wears down the item in a slot and removes it when it breaks.
## Does nothing for items that never break.
func wear_item(index: int, amount: int = 1) -> void:
	if !parent.is_local or index < 0 or index >= slots.size() or amount <= 0:
		return
	var slot := slots[index]
	if slot.is_empty() or slot.item_data.get_max_durability() <= 0:
		return
	slot.durability -= amount
	if slot.durability <= 0:
		var broken := slot.item_data
		slot.clear()
		item_broke.emit(broken)
	inventory_changed.emit()

# --- Dropping ---

## Local player. Empties the inventory and returns what was in it. Items that
## can't exist in the world stay.
func take_all() -> Array[InventorySlot]:
	var taken: Array[InventorySlot] = []
	if !parent.is_local:
		return taken
	for slot: InventorySlot in slots:
		if slot.is_empty() or slot.item_data.world_scene_path.is_empty():
			continue
		var stack := InventorySlot.new()
		stack.take_from(slot, slot.quantity)
		taken.append(stack)
	inventory_changed.emit()
	return taken

## Local player. Puts items that already left the inventory into the world. A
## client asks the server to spawn them.
func drop_at(data: ItemData, amount: int, durability: int, spawn_pos: Vector3, throw_vel: Vector3) -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_drop_item.rpc_id(1, data.resource_path, amount, durability, spawn_pos, throw_vel)
	elif !_spawn_world_item(data.resource_path, amount, durability, spawn_pos, throw_vel):
		_give_back(data, amount, durability)

func remove_at(index: int, amount: int = 1) -> void:
	if !parent.is_local or index < 0 or index >= slots.size():
		return
	var slot := slots[index]
	if slot.is_empty():
		return

	slot.quantity -= amount
	if slot.quantity <= 0:
		slot.clear()
	inventory_changed.emit()

func drop_item(index: int, amount: int = 1) -> void:
	if !parent.is_local or index < 0 or index >= slots.size():
		return
	var slot := slots[index]
	if slot.is_empty():
		return

	var data := slot.item_data
	if data.world_scene_path.is_empty():
		push_warning("Cannot drop item without world_scene_path assigned: ", data.item_name)
		return

	var actual_amount := mini(amount, slot.quantity)
	var durability := slot.durability
	remove_at(index, actual_amount)
	_spawn_or_request_drop(data, actual_amount, durability)

func drop_held_item(amount: int = -1) -> void:
	if !parent.is_local or held_slot.is_empty():
		return

	var data := held_slot.item_data
	if data.world_scene_path.is_empty():
		push_warning("Cannot drop item without world_scene_path assigned: ", data.item_name)
		return

	var actual_amount := held_slot.quantity if amount < 0 else mini(amount, held_slot.quantity)
	var durability := held_slot.durability
	held_slot.quantity -= actual_amount
	if held_slot.quantity <= 0:
		held_slot.clear()

	inventory_changed.emit()
	_spawn_or_request_drop(data, actual_amount, durability)

func _spawn_or_request_drop(data: ItemData, amount: int, durability: int) -> void:
	var origin := drop_origin if drop_origin else parent
	var forward := -origin.global_basis.z if origin else Vector3.FORWARD
	var spawn_pos := (origin.global_position if origin else Vector3.ZERO) + forward * drop_distance
	var throw_vel := forward * throw_force + Vector3.UP * 2.0
	drop_at(data, amount, durability, spawn_pos, throw_vel)
	item_dropped.emit(data)

# Server. A client has already taken the item out of its inventory, so if the
# spawn fails the host tells it to put the item back instead of losing it.
@rpc("any_peer", "call_remote", "reliable")
func _request_drop_item(item_path: String, amount: int, durability: int, spawn_pos: Vector3, throw_vel: Vector3) -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id != parent.get_multiplayer_authority():
		return
	if !_spawn_world_item(item_path, amount, durability, spawn_pos, throw_vel):
		push_warning("Drop from peer %d failed, returning %d of %s" % [sender_id, amount, item_path])
		_return_failed_drop.rpc_id(sender_id, item_path, amount, durability)

# Client (owner of this inventory). The host could not spawn the dropped item.
@rpc("any_peer", "call_remote", "reliable")
func _return_failed_drop(item_path: String, amount: int, durability: int) -> void:
	if multiplayer.get_remote_sender_id() != 1 or !parent.is_local:
		return
	var data := load(item_path) as ItemData
	if data:
		_give_back(data, amount, durability)

# Puts a failed drop back into the inventory. Never drops again, so a failing
# spawn can't loop; anything that doesn't fit is reported and lost.
func _give_back(data: ItemData, amount: int, durability: int) -> void:
	var leftover := add_item(data, amount, durability)
	if leftover > 0:
		push_warning("No room to return %d of %s after a failed drop" % [leftover, data.item_name])

func _spawn_world_item(item_path: String, amount: int, durability: int, spawn_pos: Vector3, throw_vel: Vector3) -> bool:
	var data := load(item_path) as ItemData
	if !data or data.world_scene_path.is_empty():
		return false

	if !parent.entity_spawner:
		push_error("No entity spawner on the player; cannot drop item")
		return false
	return parent.entity_spawner.spawn_dropped_item(data.world_scene_path, spawn_pos, throw_vel, amount, durability) != null
