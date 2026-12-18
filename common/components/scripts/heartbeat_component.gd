class_name HeartbeatComponent extends Node
## Plays a heartbeat to the local player while it is knocked or low on health.
## It speeds up as the bleed runs out. Local player only; nothing is synced.

@export var parent: Player
@export var health: HealthComponent
@export var knock: KnockComponent
@export var heartbeat_sound: SoundData
## Below this much health the heartbeat plays.
@export_range(1, 100) var low_health: int = 25
## Playback speed when the bleed is almost out.
@export_range(1.0, 2.0, 0.05) var fastest_pitch: float = 1.3

var _loop: LoopSound = null

func _ready() -> void:
	if !parent or !health or !knock or !heartbeat_sound:
		push_error("heartbeat component is missing a reference")
		set_process(false)
		return
	set_process(parent.is_local)
	if parent.is_local:
		_loop = LoopSound.create_2d(heartbeat_sound, self)
		_loop.fade_speed = 1.0

func _process(_delta: float) -> void:
	var is_down := knock.is_down()
	var is_low := !parent.is_dead and !parent.is_knocked and health.health < low_health
	_loop.set_level(1.0 if is_down or is_low else 0.0)
	if is_down:
		var left := knock.bleed / knock.max_bleed
		_loop.set_pitch(lerpf(fastest_pitch, 1.0, left))
	else:
		_loop.set_pitch(1.0)

static func find_in(node: Node) -> HeartbeatComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HeartbeatComponent:
			return child as HeartbeatComponent
	return null
