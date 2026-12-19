class_name InventoryUI extends Control
## Inventory and hotbar screen. Runs on each peer for its own local player only;
## binds itself on Events.local_player_ready and reports open/close through
## Events.inventory_toggled.

@export var slot_scene: PackedScene

@onready var inventory_panel: PanelContainer = %InventoryPanel
@onready var slot_grid: GridContainer = %SlotGrid
@onready var hotbar_panel: PanelContainer = %HotbarPanel
@onready var hotbar_grid: GridContainer = %HotbarGrid
@onready var held_item_container: Control = %HeldItem
@onready var held_icon: TextureRect = %HeldItem/Icon
@onready var held_count_label: Label = %HeldItem/CountLabel
@onready var item_tooltip: ItemTooltip = %ItemTooltip
@onready var inventory_hint: InventoryHint = %InventoryHint

var _inventory: InventoryComponent
var _slot_widgets: Array[InventorySlotUI] = []
var _is_open: bool = false
# The local player is dead, so the inventory stays closed.
var _is_dead: bool = false
# Slot under the mouse, -1 for none.
var _hovered_index: int = -1

func _ready() -> void:
	Events.local_player_ready.connect(_on_local_player_ready)
	Events.local_player_died.connect(_on_local_player_died)
	Events.local_player_respawned.connect(_on_local_player_respawned)
	inventory_panel.visible = false
	hotbar_panel.visible = false
	held_item_container.visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	held_item_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	if held_item_container.visible:
		held_item_container.global_position = get_global_mouse_position() - (held_item_container.size * 0.5)
	# Every frame, because leaving a panel without crossing a slot sends no signal.
	inventory_hint.show_under(_get_right_click_text(), inventory_panel)

func _unhandled_input(event: InputEvent) -> void:
	if !_inventory or _is_dead:
		return
	if event.is_action_pressed("inventory"):
		_set_inventory_open(!_is_open)

func _gui_input(event: InputEvent) -> void:
	# Clicking outside %InventoryPanel and %HotbarPanel while holding an item
	# drops it: the whole stack with the left button, one with the right.
	if !_is_open or !_inventory:
		return
	if event is InputEventMouseButton and event.pressed and !_inventory.held_slot.is_empty():
		if event.button_index == MOUSE_BUTTON_LEFT:
			_inventory.drop_held_item()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_inventory.drop_held_item(1)
			accept_event()

func _set_inventory_open(open: bool) -> void:
	_is_open = open
	inventory_panel.visible = _is_open
	# Capture clicks outside panels only while inventory is open
	mouse_filter = Control.MOUSE_FILTER_STOP if _is_open else Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _is_open else Input.MOUSE_MODE_CAPTURED

	if !_is_open and _inventory:
		_inventory.return_or_drop_held_item()

	_update_hover()
	Events.inventory_toggled.emit(_is_open)

func bind_inventory(inv: InventoryComponent) -> void:
	if !is_node_ready():
		await ready
	if inv == null:
		push_error("InventoryUI: no InventoryComponent to bind.")
		return

	if !slot_grid or !hotbar_grid:
		push_error("InventoryUI: %SlotGrid or %HotbarGrid not found.")
		return
	if !slot_scene:
		push_error("InventoryUI: Slot Scene is not assigned in the Inspector.")
		return

	if _inventory != null:
		if _inventory.inventory_changed.is_connected(_refresh):
			_inventory.inventory_changed.disconnect(_refresh)
		if _inventory.hotbar_selection_changed.is_connected(_update_hotbar_highlight):
			_inventory.hotbar_selection_changed.disconnect(_update_hotbar_highlight)

	_inventory = inv
	if !_inventory.tree_exiting.is_connected(_unbind):
		_inventory.tree_exiting.connect(_unbind)
	hotbar_panel.visible = true
	_build_grids()
	_inventory.inventory_changed.connect(_refresh)
	_inventory.hotbar_selection_changed.connect(_update_hotbar_highlight)
	_refresh()
	_update_hotbar_highlight(_inventory.selected_hotbar_index)

func _on_local_player_ready(player : Player) -> void:
	bind_inventory(InventoryComponent.find_in(player))

func _on_local_player_died() -> void:
	_is_dead = true
	if _is_open:
		_set_inventory_open(false)
	hotbar_panel.visible = false

func _on_local_player_respawned() -> void:
	_is_dead = false
	hotbar_panel.visible = _inventory != null

func _unbind() -> void:
	_inventory = null
	_is_open = false
	_hovered_index = -1
	_update_hover()
	inventory_panel.visible = false
	hotbar_panel.visible = false
	held_item_container.visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _build_grids() -> void:
	for child in hotbar_grid.get_children():
		child.queue_free()
	for child in slot_grid.get_children():
		child.queue_free()
	_slot_widgets.clear()
	_hovered_index = -1

	# Indices 0 .. hotbar_slot_count - 1 go into %HotbarGrid
	for i in range(_inventory.hotbar_slot_count):
		var widget := _create_slot_widget(i)
		# Keys 1-9 select hotbar slots (InventoryComponent).
		if i < 9:
			widget.key_text = str(i + 1)
		hotbar_grid.add_child(widget)
		_slot_widgets.append(widget)

	# Remaining indices go into %SlotGrid
	for i in range(_inventory.hotbar_slot_count, _inventory.slots.size()):
		var widget := _create_slot_widget(i)
		slot_grid.add_child(widget)
		_slot_widgets.append(widget)

func _create_slot_widget(index: int) -> InventorySlotUI:
	var widget := slot_scene.instantiate() as InventorySlotUI
	widget.slot_index = index
	widget.slot_clicked.connect(_on_slot_clicked)
	widget.hover_changed.connect(_on_slot_hover_changed)
	return widget

func _refresh() -> void:
	for i in range(_slot_widgets.size()):
		_slot_widgets[i].update_slot(_inventory.slots[i])

	if _inventory.held_slot.is_empty():
		held_item_container.visible = false
		held_icon.texture = null
		held_count_label.text = ""
	else:
		held_item_container.visible = true
		held_icon.texture = _inventory.held_slot.item_data.icon
		held_count_label.text = str(_inventory.held_slot.quantity) if _inventory.held_slot.quantity > 1 else ""
	_update_hover()

func _update_hotbar_highlight(selected_index: int) -> void:
	for i in range(_inventory.hotbar_slot_count):
		if i < _slot_widgets.size():
			_slot_widgets[i].set_selected(i == selected_index)

# Highlights the hovered slot and shows its item's name. The name is hidden while
# the cursor holds a stack.
func _update_hover() -> void:
	for i in range(_slot_widgets.size()):
		_slot_widgets[i].set_hovered(_is_open and i == _hovered_index)
	if !_is_open or !_inventory or _hovered_index < 0 or !_inventory.held_slot.is_empty():
		item_tooltip.visible = false
		return
	var slot := _inventory.slots[_hovered_index]
	if slot.is_empty():
		item_tooltip.visible = false
		return
	item_tooltip.show_for(slot.item_data, _slot_widgets[_hovered_index])

# What a right click does at the mouse now, empty for nothing. Follows
# InventoryComponent.handle_slot_right_click() and _gui_input().
func _get_right_click_text() -> String:
	if !_is_open or !_inventory:
		return ""
	var held := _inventory.held_slot
	if _hovered_index < 0:
		return "Drop one" if !held.is_empty() and _is_mouse_outside_panels() else ""
	var slot := _inventory.slots[_hovered_index]
	if held.is_empty():
		if slot.is_empty():
			return ""
		return "Take half" if slot.quantity > 1 else "Take"
	var has_room := slot.is_empty() or (slot.item_data == held.item_data and slot.quantity < slot.item_data.stack_size)
	return "Place one" if has_room else ""

func _is_mouse_outside_panels() -> bool:
	var mouse := get_global_mouse_position()
	return !inventory_panel.get_global_rect().has_point(mouse) and !hotbar_panel.get_global_rect().has_point(mouse)

func _on_slot_hover_changed(index: int, is_hovered: bool) -> void:
	if is_hovered:
		_hovered_index = index
	elif _hovered_index == index:
		_hovered_index = -1
	_update_hover()

func _on_slot_clicked(index: int, button_index: MouseButton) -> void:
	if !_inventory or !_is_open:
		return
	if button_index == MOUSE_BUTTON_LEFT:
		_inventory.handle_slot_left_click(index)
	elif button_index == MOUSE_BUTTON_RIGHT:
		_inventory.handle_slot_right_click(index)
