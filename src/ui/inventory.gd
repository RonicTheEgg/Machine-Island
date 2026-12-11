class_name InventoryUI extends Control

@export var slot_scene: PackedScene

@onready var slot_grid: GridContainer = %SlotGrid

var _inventory: InventoryComponent
var _slot_widgets: Array[InventorySlotUI] = []

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		visible = not visible
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED

func bind_inventory(inv: InventoryComponent) -> void:
	# Wait until InventoryUI's @onready variables (like %SlotGrid) are initialized
	if not is_node_ready():
		await ready

	if not slot_grid:
		push_error("InventoryUI: %SlotGrid not found.")
		return
	if not slot_scene:
		push_error("InventoryUI: Slot Scene is not assigned in the Inspector.")
		return

	if _inventory != null and _inventory.inventory_changed.is_connected(_refresh):
		_inventory.inventory_changed.disconnect(_refresh)

	_inventory = inv
	_build_grid()
	_inventory.inventory_changed.connect(_refresh)
	_refresh()

func _build_grid() -> void:
	for child in slot_grid.get_children():
		child.queue_free()
	_slot_widgets.clear()

	for i in range(_inventory.slot_count):
		var widget := slot_scene.instantiate() as InventorySlotUI
		slot_grid.add_child(widget)
		_slot_widgets.append(widget)

func _refresh() -> void:
	for i in range(_slot_widgets.size()):
		_slot_widgets[i].update_slot(_inventory.slots[i])
