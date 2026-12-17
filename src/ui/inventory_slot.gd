class_name InventorySlotUI extends PanelContainer
## One inventory or hotbar slot: icon, count, and a durability bar on worn tools.

signal slot_clicked(slot_index: int, button_index: MouseButton)

@onready var icon: TextureRect = $Icon
@onready var count_label: Label = $CountLabel
@onready var durability_bar: ProgressBar = %DurabilityBar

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
	_update_durability(slot)

func set_selected(is_selected: bool) -> void:
	self_modulate = Color(1.4, 1.4, 1.4, 1.0) if is_selected else Color(1.0, 1.0, 1.0, 1.0)

# Only worn tools show the bar: green when nearly new, red when about to break.
func _update_durability(slot: InventorySlot) -> void:
	var max_durability := 0 if slot == null or slot.is_empty() else slot.item_data.get_max_durability()
	durability_bar.visible = max_durability > 0 and slot.durability < max_durability
	if !durability_bar.visible:
		return
	var left := float(slot.durability) / max_durability
	durability_bar.value = left
	durability_bar.self_modulate = Color.from_hsv(left * 0.33, 0.8, 0.95)
