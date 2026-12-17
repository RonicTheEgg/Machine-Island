class_name ProgressRing extends Control
## A ring that fills up clockwise. Hidden at 0.

@export var radius: float = 34.0
@export var width: float = 6.0
@export var fill_color: Color = Color.WHITE
@export var track_color: Color = Color(0.0, 0.0, 0.0, 0.4)

## 0 to 1.
var value: float = 0.0:
	set(new_value):
		if is_equal_approx(new_value, value):
			return
		value = new_value
		visible = value > 0.0
		queue_redraw()

func _ready() -> void:
	visible = value > 0.0

func _draw() -> void:
	var center := size / 2.0
	draw_arc(center, radius, 0.0, TAU, 64, track_color, width, true)
	draw_arc(center, radius, -PI / 2.0, -PI / 2.0 + TAU * minf(value, 1.0), 64, fill_color, width, true)
