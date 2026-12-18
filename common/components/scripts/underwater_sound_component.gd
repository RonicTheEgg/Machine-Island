class_name UnderwaterSoundComponent extends Node
## Plays the underwater ambience to the local player while its camera is below
## the water's surface. Local player only; nothing is synced.

@export var parent: Player
@export var camera: Camera3D
@export var underwater_sound: SoundData

var _water: WaterComponent = null
var _loop: LoopSound = null

func _ready() -> void:
	if !parent or !camera or !underwater_sound:
		push_error("underwater sound component is missing a reference")
		set_process(false)
		return
	set_process(parent.is_local)
	if parent.is_local:
		_loop = LoopSound.create_2d(underwater_sound, self)
		_loop.fade_speed = 6.0

func _process(_delta: float) -> void:
	# The level loads after the first player and can be replaced.
	if !is_instance_valid(_water):
		_water = WaterComponent.find_for(self)
	var is_under := _water != null and camera.current and _water.get_depth(camera.global_position) > 0.0
	_loop.set_level(1.0 if is_under else 0.0)

static func find_in(node: Node) -> UnderwaterSoundComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is UnderwaterSoundComponent:
			return child as UnderwaterSoundComponent
	return null
