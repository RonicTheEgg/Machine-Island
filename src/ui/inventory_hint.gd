class_name InventoryHint extends HBoxContainer
## Line under the inventory that says what a right click does now. Local UI only.

## Space between the panel and the line, in pixels.
@export var gap: float = 12.0

@onready var hint_label: Label = %HintLabel

func _ready() -> void:
	visible = false

## Shows the text centred under the panel. An empty text hides the line.
func show_under(text: String, panel: Control) -> void:
	visible = !text.is_empty()
	if !visible:
		return
	hint_label.text = text
	# Shrinks back to the text after a longer one.
	reset_size()
	var panel_rect := panel.get_global_rect()
	global_position = Vector2(panel_rect.get_center().x - size.x * 0.5, panel_rect.end.y + gap).round()
