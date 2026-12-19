class_name StepSoundComponent extends Node
## Plays a footstep for every stride a body walks. Every peer by itself, from the
## movement of the visual model, so nothing is synced.

## Moving further in one frame is a teleport, not a step, in metres.
const _MAX_FRAME_DISTANCE: float = 2.0

## Moves smoothly on every peer. Its scale lengthens the stride.
@export var visual: Node3D
@export var step_sound: SoundData
## Optional. No steps while it has a true is_swimming.
@export var body: Node3D
## Distance between two steps at a scale of 1, in metres.
@export var stride: float = 2.6
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0

var _walked: float = 0.0
var _last_position: Vector3 = Vector3.INF

func _ready() -> void:
	if !visual or !step_sound:
		push_error("step sound component is missing a reference")
		set_process(false)

func _process(_delta: float) -> void:
	var at := visual.global_position
	var moved := at - _last_position if _last_position.is_finite() else Vector3.ZERO
	_last_position = at
	moved.y = 0.0
	if moved.length() > _MAX_FRAME_DISTANCE or (body and body.get(&"is_swimming")):
		return
	_walked += moved.length()
	if _walked >= stride * visual.scale.x:
		_walked = 0.0
		OneShotSound.play_at(step_sound, visual, at, volume_db)

static func find_in(node: Node) -> StepSoundComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is StepSoundComponent:
			return child as StepSoundComponent
	return null
