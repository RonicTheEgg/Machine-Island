class_name ItemTooltip extends PanelContainer
## Small label with an item's name, shown next to a slot. Local UI only. Placed
## by the slot and not by the mouse, so it can also follow controller focus.

## Space between the slot and the tooltip, in pixels.
@export var gap: float = 8.0

@onready var name_label: Label = %NameLabel

func _ready() -> void:
	visible = false

## Shows the item's name above the slot, or below it if there is no room.
func show_for(item: ItemData, slot: Control) -> void:
	name_label.text = item.item_name
	visible = true
	# Shrinks back to the text after a longer name.
	reset_size()
	var slot_rect := slot.get_global_rect()
	var screen := get_viewport_rect().size
	var target := Vector2(slot_rect.get_center().x - size.x * 0.5, slot_rect.position.y - size.y - gap)
	if target.y < 0.0:
		target.y = slot_rect.end.y + gap
	target.x = clampf(target.x, 0.0, maxf(screen.x - size.x, 0.0))
	global_position = target.round()
