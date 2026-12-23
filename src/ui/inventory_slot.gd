class_name InventorySlotUI extends PanelContainer
## One inventory or hotbar slot: icon, count, a durability bar on worn tools, and
## the key that selects it. Looks come from ui_theme.tres (InventorySlot...).

signal slot_clicked(slot_index: int, button_index: MouseButton)
signal slot_double_clicked(slot_index: int)
signal hover_changed(slot_index: int, is_hovered: bool)

var slot_index: int = -1
## Shown in the corner, set before the slot enters the tree. Empty for no key.
var key_text: String = ""

var _is_selected: bool = false
var _is_hovered: bool = false

@onready var icon: TextureRect = $Icon
@onready var count_label: Label = $CountLabel
@onready var durability_bar: ProgressBar = %DurabilityBar
@onready var key_label: Label = %KeyLabel

func _ready() -> void:
	key_label.text = key_text
	key_label.visible = !key_text.is_empty()
	mouse_entered.connect(_on_hover_changed.bind(true))
	mouse_exited.connect(_on_hover_changed.bind(false))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
			slot_double_clicked.emit(slot_index)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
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
	_is_selected = is_selected
	_update_style()

func set_hovered(is_hovered: bool) -> void:
	_is_hovered = is_hovered
	_update_style()

func _update_style() -> void:
	if _is_selected:
		theme_type_variation = &"InventorySlotSelected"
	elif _is_hovered:
		theme_type_variation = &"InventorySlotHovered"
	else:
		theme_type_variation = &"InventorySlot"

func _on_hover_changed(is_hovered: bool) -> void:
	hover_changed.emit(slot_index, is_hovered)

# Only worn tools show the bar: green when nearly new, red when about to break.
func _update_durability(slot: InventorySlot) -> void:
	var max_durability := 0 if slot == null or slot.is_empty() else slot.item_data.get_max_durability()
	durability_bar.visible = max_durability > 0 and slot.durability < max_durability
	if !durability_bar.visible:
		return
	var left := float(slot.durability) / max_durability
	durability_bar.value = left
	durability_bar.self_modulate = Color.from_hsv(left * 0.33, 0.8, 0.95)
