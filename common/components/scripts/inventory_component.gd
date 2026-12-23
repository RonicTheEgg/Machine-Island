class_name InventoryComponent extends Node
## Holds a player's items and the rules for moving them between slots.
## Server: the real inventory of every player. Owning client: a copy that shows
## its own actions at once; InventorySyncComponent keeps it right. Other clients:
## no slots. Changes made on a client only last until the server's next word, so
## anything that matters goes through InventorySyncComponent.request().

signal inventory_changed
signal hotbar_selection_changed(selected_index: int)
## Emitted on the server and for the owner when a tool runs out of durability.
signal item_broke(item: ItemData)

## Index of the stack on the cursor, where a slot index is expected.
const CURSOR: int = -1

@export var parent: Player
@export var hotbar_slot_count: int = 9
@export var inventory_slot_count: int = 27
## Given to every player when it spawns, hotbar first.
@export var starting_items: Array[ItemData] = []

var slots: Array[InventorySlot] = []
var held_slot: InventorySlot = InventorySlot.new()
## The owner's choice. The server knows it too, other clients don't.
var selected_hotbar_index: int = 0

var _open_changes: int = 0
var _has_changed: bool = false

func _ready() -> void:
	if !parent:
		push_error("No parent assigned to inventory component")
		return
	var is_server := !NetworkHandler.using_multiplayer or multiplayer.is_server()
	if !parent.is_local and !is_server:
		return
	slots.resize(hotbar_slot_count + inventory_slot_count)
	for i: int in slots.size():
		slots[i] = InventorySlot.new()
	if is_server:
		for item: ItemData in starting_items:
			add_item(item)

static func find_in(node: Node) -> InventoryComponent:
	return ComponentFinder.find(node, InventoryComponent) as InventoryComponent

## False on clients for the inventories of other players.
func has_slots() -> bool:
	return !slots.is_empty()

func select_hotbar_slot(index: int) -> void:
	if index < 0 or index >= hotbar_slot_count:
		return
	selected_hotbar_index = index
	hotbar_selection_changed.emit(selected_hotbar_index)

## The slot at an index, or the cursor's for CURSOR. null if there is none.
func get_slot(index: int) -> InventorySlot:
	if index == CURSOR:
		return held_slot
	return slots[index] if index >= 0 and index < slots.size() else null

## The item in a slot, or null.
func get_item_at(index: int) -> ItemData:
	var slot := get_slot(index)
	return slot.item_data if slot and !slot.is_empty() else null

## The item in the selected hotbar slot, or null.
func get_selected_item() -> ItemData:
	return get_item_at(selected_hotbar_index)

## Every slot, and the cursor as the last one.
func get_stacks() -> Array[InventorySlot]:
	var stacks := slots.duplicate()
	stacks.append(held_slot)
	return stacks

## Between these two, inventory_changed waits and then comes once.
func begin_changes() -> void:
	_open_changes += 1

func end_changes() -> void:
	_open_changes -= 1
	if _open_changes == 0 and _has_changed:
		_has_changed = false
		inventory_changed.emit()

## Overwrites everything with stacks in the order of get_stacks().
func set_stacks(stacks: Array[InventorySlot]) -> void:
	var own := get_stacks()
	for i: int in mini(own.size(), stacks.size()):
		own[i].copy_from(stacks[i])
	_changed()

# --- Putting in and counting ---

## Returns how many did not fit. A negative durability means a new item.
func add_item(data: ItemData, amount: int = 1, durability: int = -1) -> int:
	if data == null or amount <= 0:
		return amount

	var remaining := amount

	# 1. Fill existing partial stacks (hotbar indices 0..hotbar_slot_count-1 are checked first)
	for slot: InventorySlot in slots:
		if remaining == 0:
			break
		if !slot.is_empty() and slot.item_data == data and slot.quantity < data.stack_size:
			var to_add := mini(data.stack_size - slot.quantity, remaining)
			slot.quantity += to_add
			remaining -= to_add

	# 2. Fill empty slots (hotbar indices 0..hotbar_slot_count-1 fill before main inventory)
	for slot: InventorySlot in slots:
		if remaining == 0:
			break
		if slot.is_empty():
			slot.item_data = data
			slot.quantity = mini(data.stack_size, remaining)
			slot.durability = data.get_max_durability() if durability < 0 else durability
			remaining -= slot.quantity

	if remaining != amount:
		_changed()
	return remaining

func get_available_space_for(data: ItemData) -> int:
	if data == null:
		return 0
	var space := 0
	for slot: InventorySlot in slots:
		if slot.is_empty():
			space += data.stack_size
		elif slot.item_data == data and slot.quantity < data.stack_size:
			space += data.stack_size - slot.quantity
	return space

## True if every cost is in the slots. The cursor doesn't count.
func has_items(costs: Array[ItemCost]) -> bool:
	for cost: ItemCost in costs:
		if count_item(cost.item) < cost.amount:
			return false
	return true

func count_item(data: ItemData) -> int:
	var count := 0
	for slot: InventorySlot in slots:
		if !slot.is_empty() and slot.item_data == data:
			count += slot.quantity
	return count

# --- Taking out ---

## Takes all the costs out, or nothing if something is missing.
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
			_take(slot, taken)
	_changed()
	return true

## Takes items out of a slot or off the CURSOR. False if there were too few.
func remove_at(index: int, amount: int = 1) -> bool:
	var slot := get_slot(index)
	if slot == null or slot.is_empty() or amount <= 0 or slot.quantity < amount:
		return false
	_take(slot, amount)
	_changed()
	return true

## Empties the inventory and the cursor and returns what was in it. Items that
## can't exist in the world stay.
func take_all() -> Array[InventorySlot]:
	var taken: Array[InventorySlot] = []
	for slot: InventorySlot in get_stacks():
		if slot.is_empty() or slot.item_data.world_scene_path.is_empty():
			continue
		var stack := InventorySlot.new()
		stack.take_from(slot, slot.quantity)
		taken.append(stack)
	_changed()
	return taken

## Wears down the item in a slot and removes it when it breaks. Does nothing for
## items that never break.
func wear_item(index: int, amount: int = 1) -> void:
	var slot := get_slot(index)
	if slot == null or slot.is_empty() or amount <= 0 or slot.item_data.get_max_durability() <= 0:
		return
	slot.durability -= amount
	if slot.durability <= 0:
		var broken := slot.item_data
		slot.clear()
		item_broke.emit(broken)
	_changed()

# --- Moving stacks with the cursor. All return false if nothing changed. ---

## Left click: takes the stack, puts it down, adds to the same item or swaps.
func click_left(index: int) -> bool:
	if index < 0 or index >= slots.size():
		return false
	var clicked := slots[index]

	# Not holding anything: pick up the entire stack from the slot
	if held_slot.is_empty():
		if clicked.is_empty():
			return false
		held_slot.take_from(clicked, clicked.quantity)
	# Holding an item and clicked an empty slot: place the whole stack
	elif clicked.is_empty():
		clicked.take_from(held_slot, held_slot.quantity)
	# Holding the same item type: merge up to stack_size
	elif clicked.item_data == held_slot.item_data:
		var to_move := mini(clicked.item_data.stack_size - clicked.quantity, held_slot.quantity)
		if to_move <= 0:
			return false
		clicked.quantity += to_move
		_take(held_slot, to_move)
	# Holding a different item type: swap held stack with slot stack
	else:
		clicked.swap_with(held_slot)
	_changed()
	return true

## Right click: takes half the stack (rounded up), or places one.
func click_right(index: int) -> bool:
	if !held_slot.is_empty():
		return place_one(index)
	if index < 0 or index >= slots.size() or slots[index].is_empty():
		return false
	held_slot.take_from(slots[index], ceili(slots[index].quantity / 2.0))
	_changed()
	return true

## Puts one item from the cursor into an empty slot or onto the same item.
func place_one(index: int) -> bool:
	if index < 0 or index >= slots.size() or held_slot.is_empty():
		return false
	var slot := slots[index]
	if slot.is_empty():
		slot.take_from(held_slot, 1)
	elif slot.item_data == held_slot.item_data and slot.quantity < slot.item_data.stack_size:
		slot.quantity += 1
		_take(held_slot, 1)
	else:
		return false
	_changed()
	return true

## Double click: takes everything of the cursor's item onto the cursor, up to the
## stack size. With an empty cursor the item in the slot counts. Small stacks go
## first, so full ones stay whole if they can.
func gather(index: int) -> bool:
	if held_slot.is_empty() and !click_left(index):
		return false
	var data := held_slot.item_data
	for takes_full: bool in [false, true]:
		for slot: InventorySlot in slots:
			var amount := mini(slot.quantity, data.stack_size - held_slot.quantity)
			if slot.item_data != data or amount <= 0 or (slot.quantity >= data.stack_size) != takes_full:
				continue
			held_slot.quantity += amount
			_take(slot, amount)
	_changed()
	return true

## Puts the cursor's stack back into the slots. What doesn't fit stays on it.
func put_cursor_back() -> bool:
	if held_slot.is_empty():
		return false
	held_slot.quantity = add_item(held_slot.item_data, held_slot.quantity, held_slot.durability)
	if held_slot.quantity <= 0:
		held_slot.clear()
	_changed()
	return true

func _take(slot: InventorySlot, amount: int) -> void:
	slot.quantity -= amount
	if slot.quantity <= 0:
		slot.clear()

func _changed() -> void:
	if _open_changes > 0:
		_has_changed = true
	else:
		inventory_changed.emit()
