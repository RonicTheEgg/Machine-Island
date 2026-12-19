class_name LureComponent extends Node
## Draws wandering enemies to a burning fire at night. They come to have a look;
## they only chase players they notice themselves. Server only.

@export var parent: Node3D
@export var fuel: FuelComponent
## How far away they notice it.
@export_range(0.0, 200.0, 1.0, "suffix:m") var radius: float = 40.0
## They stop about this far from it.
@export_range(0.0, 50.0, 0.5, "suffix:m") var keep_away: float = 4.0
@export_range(0.5, 60.0, 0.5, "suffix:s") var interval: float = 5.0

var _wait_left: float = 0.0

func _ready() -> void:
	set_process(false)
	if !parent or !fuel:
		push_error("lure component is missing a reference")
		return
	set_process(!NetworkHandler.using_multiplayer or multiplayer.is_server())

func _process(delta: float) -> void:
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_wait_left = interval
	var clock := DayNightComponent.find_for(self)
	if fuel.is_lit() and clock and clock.is_night():
		SensesComponent.lure(parent, radius, keep_away)

static func find_in(node: Node) -> LureComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is LureComponent:
			return child as LureComponent
	return null
