class_name InventoryHint extends HBoxContainer
## Line under the inventory that says what a right click and the drop key do now.
## Local UI only.

## Space between the panel and the line, in pixels.
@export var gap: float = 12.0

@onready var right_click: Control = %RightClick
@onready var hint_label: Label = %HintLabel
@onready var drop: Control = %Drop
@onready var drop_label: Label = %DropLabel

func _ready() -> void:
	visible = false

## Shows the texts centred under the panel. An empty one is left out, and without
## both the line hides.
func show_under(right_click_text: String, drop_text: String, panel: Control) -> void:
	right_click.visible = !right_click_text.is_empty()
	drop.visible = !drop_text.is_empty()
	visible = right_click.visible or drop.visible
	if !visible:
		return
	hint_label.text = right_click_text
	drop_label.text = drop_text
	# Shrinks back to the text after a longer one.
	reset_size()
	var panel_rect := panel.get_global_rect()
	global_position = Vector2(panel_rect.get_center().x - size.x * 0.5, panel_rect.end.y + gap).round()
