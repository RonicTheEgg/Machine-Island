class_name SwimSoundComponent extends Node
## Plays the swimming strokes while a player swims, treading water while it
## floats still, and a splash when it falls into deep water. Every peer works it
## out from the movement it sees, so nothing is synced.

# Speed of the visual model is smoothed this fast. Higher is faster.
const SPEED_SMOOTHING: float = 8.0
# Moving further than this in one frame is a teleport.
const MAX_FRAME_DISTANCE: float = 2.0

@export var parent: Player
## The visual model, which moves smoothly on remote peers too.
@export var visual: Node3D
@export var splash_sound: SoundData
@export var big_splash_sound: SoundData
@export var strokes_sound: SoundData
@export var tread_sound: SoundData
## Falling in slower than this makes no splash, in m/s.
@export var splash_speed: float = 3.0
## Falling in at least this fast makes the big splash, in m/s.
@export var big_splash_speed: float = 9.0
## Swimming faster than this plays the strokes instead of treading, in m/s.
@export var stroke_speed: float = 0.8
## Height of the water line above the feet of a swimming player, in metres.
@export var surface_height: float = 2.1
## Your own sounds are this much quieter than other players'.
@export var local_volume_db: float = -4.0

var _velocity: Vector3 = Vector3.ZERO
var _last_position: Vector3 = Vector3.ZERO
var _was_swimming: bool = false
var _strokes: LoopSound = null
var _tread: LoopSound = null

func _ready() -> void:
	if !parent or !visual or !splash_sound or !big_splash_sound or !strokes_sound or !tread_sound:
		push_error("swim sound component is missing a reference")
		set_process(false)
		return
	_last_position = visual.global_position
	var extra_db := local_volume_db if parent.is_local else 0.0
	_strokes = LoopSound.create_3d(strokes_sound, parent, Vector3.UP * surface_height)
	_strokes.extra_db = extra_db
	_tread = LoopSound.create_3d(tread_sound, parent, Vector3.UP * surface_height)
	_tread.extra_db = extra_db

func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var moved := visual.global_position - _last_position
	_last_position = visual.global_position
	if moved.length() < MAX_FRAME_DISTANCE:
		_velocity = _velocity.lerp(moved / delta, 1.0 - exp(-SPEED_SMOOTHING * delta))
	else:
		_velocity = Vector3.ZERO

	if parent.is_swimming and !_was_swimming:
		_splash(-_velocity.y)
	_was_swimming = parent.is_swimming

	var is_awake := parent.is_swimming and !parent.is_dead and !parent.is_knocked
	var is_moving := Vector2(_velocity.x, _velocity.z).length() > stroke_speed
	_strokes.set_level(1.0 if is_awake and is_moving else 0.0)
	_tread.set_level(1.0 if is_awake and !is_moving else 0.0)

static func find_in(node: Node) -> SwimSoundComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is SwimSoundComponent:
			return child as SwimSoundComponent
	return null

func _splash(fall_speed: float) -> void:
	if fall_speed < splash_speed:
		return
	var sound := big_splash_sound if fall_speed >= big_splash_speed else splash_sound
	OneShotSound.play_at(sound, parent, parent.global_position + Vector3.UP * surface_height,
		local_volume_db if parent.is_local else 0.0)
