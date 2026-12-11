class_name InventorySlot extends RefCounted

var item_data: ItemData = null
var quantity: int = 0

func is_empty() -> bool:
	return item_data == null or quantity <= 0

func clear() -> void:
	item_data = null
	quantity = 0
