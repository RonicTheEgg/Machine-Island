class_name InventoryControlsComponent extends Node
## Reads the local player's hotbar keys, mouse wheel and drop key. Holding the
## drop key keeps dropping. Owning peer only.

@export var parent: Player
@export var inventory: InventoryComponent
@export var actions: InventoryActionsComponent
## How long the drop key is held before it goes on dropping.
@export_range(0.1, 5.0, 0.05, "suffix:s") var hold_delay: float = 0.5
## Time between two items then. The server allows InventoryActionsComponent.drop_rate.
@export_range(0.05, 2.0, 0.01, "suffix:s") var drop_interval: float = 0.1

## Slot under the mouse in the open inventory, -1 for none. Set by InventoryUI.
var hovered_slot: int = -1

# What the held key drops. It ends with the stack, or when the mouse, the cursor
# or the hotbar moves on, so it never starts on something else.
var _source: int = 0
var _item: ItemData = null
var _wait_left: float = 0.0

func _ready() -> void:
	set_process(false)
	set_process_unhandled_input(false)
	if !parent or !inventory or !actions:
		push_error("inventory controls component is missing a reference")
		return
	set_process_unhandled_input(parent.is_local)
	if parent.is_local:
		Events.pause_toggled.connect(func(_is_paused: bool) -> void: set_process(false))

# Only while the drop key is held.
func _process(delta: float) -> void:
	if !Input.is_action_pressed("drop") or !_can_act() or _get_drop_source() != _source or inventory.get_item_at(_source) != _item:
		set_process(false)
		return
	_wait_left -= delta
	if _wait_left <= 0.0:
		# One per frame at most, so a hitch isn't made up for in one go.
		_wait_left = maxf(_wait_left + drop_interval, 0.0)
		actions.drop(_source)

func _unhandled_input(event: InputEvent) -> void:
	if !_can_act():
		return
	if event.is_action_pressed("drop"):
		_start_dropping()
		return

	# Allow hotbar slot switching via scroll wheel or number keys (1-9) when inventory is closed
	if parent.is_inventory_open:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_select(posmod(inventory.selected_hotbar_index - 1, inventory.hotbar_slot_count))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_select(posmod(inventory.selected_hotbar_index + 1, inventory.hotbar_slot_count))
	elif event is InputEventKey and event.pressed and !event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			_select(event.keycode - KEY_1)

static func find_in(node: Node) -> InventoryControlsComponent:
	return ComponentFinder.find(node, InventoryControlsComponent) as InventoryControlsComponent

func _can_act() -> bool:
	return !parent.is_dead and !parent.is_knocked and !parent.is_typing

func _select(index: int) -> void:
	inventory.select_hotbar_slot(index)

func _start_dropping() -> void:
	_source = _get_drop_source()
	_item = inventory.get_item_at(_source)
	if _item == null or !actions.drop(_source):
		return
	_wait_left = hold_delay
	set_process(true)

# The stack on the cursor, then the slot under the mouse, then the hand.
func _get_drop_source() -> int:
	if !inventory.held_slot.is_empty():
		return InventoryComponent.CURSOR
	if parent.is_inventory_open and hovered_slot >= 0:
		return hovered_slot
	return inventory.selected_hotbar_index
