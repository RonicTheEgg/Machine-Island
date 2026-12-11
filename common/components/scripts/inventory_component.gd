class_name InventoryComponent extends Node

signal inventory_changed

@export var slot_count: int = 20

var slots: Array[InventorySlot] = []

func _ready() -> void:
	slots.resize(slot_count)
	for i in range(slot_count):
		slots[i] = InventorySlot.new()

## Adds items to existing partial stacks first, then empty slots.
## Returns any leftover quantity that could not fit.
func add_item(data: ItemData, amount: int = 1) -> int:
	if data == null or amount <= 0:
		return amount

	var remaining := amount

	# 1. Fill existing partial stacks
	for slot in slots:
		if not slot.is_empty() and slot.item_data == data and slot.quantity < data.stack_size:
			var space := data.stack_size - slot.quantity
			var to_add := mini(space, remaining)
			slot.quantity += to_add
			remaining -= to_add
			if remaining == 0:
				inventory_changed.emit()
				return 0

	# 2. Fill empty slots
	for slot in slots:
		if slot.is_empty():
			var to_add := mini(data.stack_size, remaining)
			slot.item_data = data
			slot.quantity = to_add
			remaining -= to_add
			if remaining == 0:
				inventory_changed.emit()
				return 0

	if remaining != amount:
		inventory_changed.emit()
	return remaining

func remove_at(index: int, amount: int = 1) -> void:
	if index < 0 or index >= slots.size():
		return
	var slot := slots[index]
	if slot.is_empty():
		return

	slot.quantity -= amount
	if slot.quantity <= 0:
		slot.clear()
	inventory_changed.emit()
