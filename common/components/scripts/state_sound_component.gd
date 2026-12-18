class_name StateSoundComponent extends Node
## Plays the one-shot sounds of the player's state changes: knocked, revived,
## picked up, put down, struggled free, kneeling to revive, died and out of
## breath. Every peer follows the synced events, so nothing extra is sent. Out of
## breath is the exception: stamina only exists on the owning peer, so only it
## hears that.

## Events this soon after the player appears are a late joiner catching up on
## the state, not something that just happened, in seconds.
const SETTLE_TIME: float = 1.0

@export var parent: Player
@export var voice: VoiceComponent
@export var knock: KnockComponent
@export var revive: ReviveComponent
@export var death: DeathComponent
@export var stamina: StaminaComponent

@export_group("Sounds")
@export var knock_fall_sound: SoundData
@export var death_body_sound: SoundData
@export var revive_kneel_sound: SoundData
@export var carry_pickup_sound: SoundData
@export var carry_putdown_sound: SoundData
@export var carry_breakfree_sound: SoundData

## Where the body sounds play, above the player's feet, in metres.
@export var body_height: float = 0.5

var _is_settled: bool = false
var _was_carried: bool = false
var _broke_free: bool = false

func _ready() -> void:
	if !parent or !voice or !knock or !revive or !death or !stamina:
		push_error("state sound component is missing a reference")
		return
	knock.state_changed.connect(_on_knock_state_changed)
	knock.carrier_changed.connect(_on_carrier_changed)
	knock.broke_free.connect(_on_broke_free)
	revive.reviving_changed.connect(_on_reviving_changed)
	death.died.connect(_on_died)
	if parent.is_local:
		stamina.exhausted_changed.connect(_on_exhausted_changed)
	get_tree().create_timer(SETTLE_TIME).timeout.connect(func() -> void: _is_settled = true)

static func find_in(node: Node) -> StateSoundComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is StateSoundComponent:
			return child as StateSoundComponent
	return null

func _play_body(sound: SoundData) -> void:
	if _is_settled:
		OneShotSound.play_at(sound, parent, parent.global_position + Vector3.UP * body_height)

func _play_voice(line: VoiceComponent.Line) -> void:
	if _is_settled:
		voice.play(line)

func _on_knock_state_changed(state: KnockComponent.State) -> void:
	if parent.is_dead:
		return
	match state:
		KnockComponent.State.DOWN:
			_play_body(knock_fall_sound)
			_play_voice(VoiceComponent.Line.KNOCK_GROAN)
		KnockComponent.State.GETTING_UP:
			_play_voice(VoiceComponent.Line.REVIVED_GASP)

func _on_carrier_changed(carrier: Player) -> void:
	if carrier != null:
		_play_body(carry_pickup_sound)
	elif _was_carried and !parent.is_dead:
		_play_body(carry_breakfree_sound if _broke_free else carry_putdown_sound)
	_was_carried = carrier != null
	_broke_free = false

func _on_broke_free() -> void:
	_broke_free = true

func _on_reviving_changed(is_reviving: bool) -> void:
	if is_reviving:
		_play_body(revive_kneel_sound)

func _on_died(_drops_items: bool) -> void:
	_play_voice(VoiceComponent.Line.DEATH)
	_play_body(death_body_sound)

# Owning peer.
func _on_exhausted_changed(is_exhausted: bool) -> void:
	# Running out in deep water is drowning, which is silent.
	if is_exhausted and !parent.is_dead and !parent.is_knocked and !parent.is_swimming:
		_play_voice(VoiceComponent.Line.OUT_OF_BREATH)
