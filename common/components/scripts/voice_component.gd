class_name VoiceComponent extends Node
## Plays the player's voice lines (hurt, death, knocked, revived, out of breath)
## from its head. Plays on the peer that calls it; callers decide which peers.

enum Line {
	HURT,
	DEATH,
	KNOCK_GROAN,
	REVIVED_GASP,
	OUT_OF_BREATH,
}

@export var parent: Player
## Male or female. Every player has the default until skins can be picked;
## then the skin choice sets it, and it has to be synced.
@export var voice: VoiceData
## Height of the mouth above the player's feet, in metres.
@export var mouth_height: float = 1.7

func _ready() -> void:
	if !parent or !voice:
		push_error("voice component is missing a reference")

static func find_in(node: Node) -> VoiceComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is VoiceComponent:
			return child as VoiceComponent
	return null

func play(line: Line, extra_db: float = 0.0) -> void:
	if !voice:
		return
	OneShotSound.play_at(_get_sound(line), parent, parent.global_position + Vector3.UP * mouth_height, extra_db)

func _get_sound(line: Line) -> SoundData:
	match line:
		Line.HURT:
			return voice.hurt
		Line.DEATH:
			return voice.death
		Line.KNOCK_GROAN:
			return voice.knock_groan
		Line.REVIVED_GASP:
			return voice.revived_gasp
		Line.OUT_OF_BREATH:
			return voice.out_of_breath
	return null
