class_name InventorySlotUI extends PanelContainer

signal slot_clicked(slot_index: int, button_index: MouseButton)

@onready var icon: TextureRect = $Icon
@onready var count_label: Label = $CountLabel

var slot_index: int = -1

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			slot_clicked.emit(slot_index, event.button_index)
			accept_event()

func update_slot(slot: InventorySlot) -> void:
	if slot == null or slot.is_empty():
		icon.texture = null
		count_label.text = ""
	else:
		icon.texture = slot.item_data.icon
		count_label.text = str(slot.quantity) if slot.quantity > 1 else ""

func set_selected(is_selected: bool) -> void:
	self_modulate = Color(1.4, 1.4, 1.4, 1.0) if is_selected else Color(1.0, 1.0, 1.0, 1.0)
