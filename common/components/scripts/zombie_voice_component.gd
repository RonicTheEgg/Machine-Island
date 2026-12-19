class_name ZombieVoiceComponent extends Node
## A zombie's own sounds: a groan now and then, a shriek when it spots someone
## and a last sound when it dies. Every peer by itself, from the zombie's state;
## groans don't need to come at the same moment everywhere.

@export var parent: Zombie
@export var brain: ZombieBrainComponent
@export var groan_sound: SoundData
@export var alert_sound: SoundData
@export var death_sound: SoundData
## Shortest and longest time between two groans, in seconds.
@export var groan_interval: Vector2 = Vector2(6.0, 15.0)
## Where the sounds come from, above the feet.
@export var head_height: float = 2.6

var _groan_left: float = 0.0

func _ready() -> void:
	if !parent or !brain:
		push_error("zombie voice component is missing a reference")
		set_process(false)
		return
	_groan_left = randf_range(groan_interval.x, groan_interval.y)
	brain.state_changed.connect(_on_state_changed)

func _process(delta: float) -> void:
	if brain.state in [ZombieBrainComponent.State.DEAD, ZombieBrainComponent.State.BURROW, ZombieBrainComponent.State.ALERT]:
		return
	_groan_left -= delta
	if _groan_left <= 0.0:
		_groan_left = randf_range(groan_interval.x, groan_interval.y)
		_play(groan_sound)

static func find_in(node: Node) -> ZombieVoiceComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ZombieVoiceComponent:
			return child as ZombieVoiceComponent
	return null

func _on_state_changed(state: ZombieBrainComponent.State, elapsed: float) -> void:
	# A peer that joins later doesn't hear what is over.
	if elapsed > 0.5:
		return
	match state:
		ZombieBrainComponent.State.ALERT:
			_play(alert_sound)
		ZombieBrainComponent.State.DEAD:
			_play(death_sound)

func _play(sound: SoundData) -> void:
	OneShotSound.play_at(sound, parent, parent.global_position + Vector3.UP * head_height)
