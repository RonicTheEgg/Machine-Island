class_name InventorySlotUI extends PanelContainer

@onready var icon: TextureRect = %Icon
@onready var count_label: Label = %CountLabel

# Called by InventoryUI whenever this slot's data changes
func update_slot(slot: InventorySlot) -> void:
	if slot == null or slot.is_empty():
		icon.texture = null
		count_label.text = ""
	else:
		icon.texture = slot.item_data.icon
		# Only show stack numbers if there is more than 1 item
		count_label.text = str(slot.quantity) if slot.quantity > 1 else ""
