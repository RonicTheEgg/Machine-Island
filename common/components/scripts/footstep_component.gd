class_name FootstepComponent extends Node
## Plays a step for every stride the player walks, and one when it lands. Every
## peer works it out from the movement it sees, so nothing is synced.

const MIN_SPEED: float = 0.5
# The body only moves on physics frames, so at a high frame rate many frames show
# no movement. Only this long without any counts as standing still, in seconds.
const STILL_TIME: float = 0.15
# Moving further than this in one frame is a teleport, not a step.
const MAX_FRAME_DISTANCE: float = 2.0

@export var parent: Player
## The visual model, which moves smoothly on remote peers too.
@export var visual: Node3D
@export var animation_tree: AnimationTree
@export var step_sound: SoundData
## Metres per step. Matches the camera bob (two steps per cycle).
@export var stride: float = 2.6
## Your own steps are this much quieter than other players'.
@export var local_volume_db: float = -5.0
@export var land_volume_db: float = 5.0
## Shorter falls (bumps in the ground) land silently.
@export var min_air_time: float = 0.25

var _walked: float = 0.0
var _air_time: float = 0.0
var _still_time: float = 0.0
var _last_position: Vector3 = Vector3.ZERO

func _ready() -> void:
	if !parent or !visual or !animation_tree or !step_sound:
		push_error("footstep component is missing a reference")
		set_process(false)
		return
	_last_position = visual.global_position

func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var moved := visual.global_position - _last_position
	_last_position = visual.global_position
	# Crawling, being carried and swimming make no steps.
	if parent.is_knocked or parent.is_swimming:
		_air_time = 0.0
		return
	var distance := Vector2(moved.x, moved.z).length()
	if distance > MAX_FRAME_DISTANCE:
		return
	if _is_airborne():
		_air_time += delta
		return
	if _air_time > min_air_time:
		_play(land_volume_db)
		_walked = 0.0
	_air_time = 0.0

	_walked += distance
	_still_time = _still_time + delta if distance / delta < MIN_SPEED else 0.0
	if _still_time > STILL_TIME:
		# So the first step comes soon after starting to walk.
		_walked = stride * 0.6
	if _walked >= stride:
		_walked = fmod(_walked, stride)
		_play(0.0)

static func find_in(node: Node) -> FootstepComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is FootstepComponent:
			return child as FootstepComponent
	return null

# Remote players don't simulate physics here, but their jump blend is synced.
func _is_airborne() -> bool:
	if parent.is_local:
		return !parent.is_on_floor()
	return animation_tree["parameters/Jump/blend_amount"] > 0.5

func _play(extra_db: float) -> void:
	if parent.is_local:
		extra_db += local_volume_db
	OneShotSound.play_at(step_sound, parent, visual.global_position, extra_db)
