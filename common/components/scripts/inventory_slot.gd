class_name InventorySlot extends RefCounted

var item_data: ItemData = null
var quantity: int = 0
## Hits left before the item breaks. Always 0 for items that never break.
var durability: int = 0

func is_empty() -> bool:
	return item_data == null or quantity <= 0

func clear() -> void:
	item_data = null
	quantity = 0
	durability = 0

func is_same(other: InventorySlot) -> bool:
	if is_empty() or other.is_empty():
		return is_empty() and other.is_empty()
	return item_data == other.item_data and quantity == other.quantity and durability == other.durability

func copy_from(other: InventorySlot) -> void:
	item_data = other.item_data
	quantity = other.quantity
	durability = other.durability

## Takes amount items (and their durability) from another slot into this empty one.
func take_from(other: InventorySlot, amount: int) -> void:
	item_data = other.item_data
	quantity = mini(amount, other.quantity)
	durability = other.durability
	other.quantity -= quantity
	if other.quantity <= 0:
		other.clear()

func swap_with(other: InventorySlot) -> void:
	var temp_data := item_data
	var temp_quantity := quantity
	var temp_durability := durability
	item_data = other.item_data
	quantity = other.quantity
	durability = other.durability
	other.item_data = temp_data
	other.quantity = temp_quantity
	other.durability = temp_durability
