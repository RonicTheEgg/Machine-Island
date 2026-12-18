class_name FallWindComponent extends Node
## Plays rushing wind to the local player during a long fall, louder the faster
## it falls. Local player only; nothing is synced.

@export var parent: Player
@export var wind_sound: SoundData
## The wind starts at this falling speed, in m/s.
@export_range(0.0, 100.0, 0.5, "suffix:m/s") var start_speed: float = 10.0
## Full volume from this falling speed, in m/s.
@export_range(0.0, 100.0, 0.5, "suffix:m/s") var full_speed: float = 22.0

var _loop: LoopSound = null

func _ready() -> void:
	if !parent or !wind_sound:
		push_error("fall wind component is missing a reference")
		set_physics_process(false)
		return
	set_physics_process(parent.is_local)
	if parent.is_local:
		_loop = LoopSound.create_2d(wind_sound, self)

# In the physics step, because the velocity changes there.
func _physics_process(_delta: float) -> void:
	var falling := !parent.is_on_floor() and !parent.is_swimming
	var speed := -parent.velocity.y if falling else 0.0
	_loop.set_level(clampf(inverse_lerp(start_speed, full_speed, speed), 0.0, 1.0))

static func find_in(node: Node) -> FallWindComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is FallWindComponent:
			return child as FallWindComponent
	return null
