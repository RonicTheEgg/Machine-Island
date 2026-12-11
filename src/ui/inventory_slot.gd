class_name InventorySlotUI extends PanelContainer

signal slot_right_clicked(slot_index: int, drop_all: bool)

@onready var icon: TextureRect = $Icon
@onready var count_label: Label = $CountLabel

var slot_index: int = -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		slot_right_clicked.emit(slot_index, event.shift_pressed)

func update_slot(slot: InventorySlot) -> void:
	if slot == null or slot.is_empty():
		icon.texture = null
		count_label.text = ""
	else:
		icon.texture = slot.item_data.icon
		count_label.text = str(slot.quantity) if slot.quantity > 1 else ""
