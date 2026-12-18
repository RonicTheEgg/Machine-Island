class_name UnderwaterFilter extends ColorRect
## Tints the view blue while the camera is below the water's surface. Runs on
## each peer for its own screen only. It multiplies the picture, so it stays dark
## at night. The HUD is drawn after it and keeps its colours.

var _water: WaterComponent = null

func _ready() -> void:
	visible = false

func _process(_delta: float) -> void:
	# The level loads after the HUD and can be replaced.
	if !is_instance_valid(_water):
		_water = WaterComponent.find_for(self)
	# Whichever camera shows the picture: first person, knocked or dead.
	var camera := get_viewport().get_camera_3d()
	visible = _water != null and camera != null and _water.get_depth(camera.global_position) > 0.0
