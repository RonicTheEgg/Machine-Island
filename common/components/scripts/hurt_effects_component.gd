class_name HurtEffectsComponent extends Node
## Plays the sound of a player getting hurt on every peer, and jolts the local
## player's camera. Follows HealthComponent, so nothing here is synced.

@export var parent: Player
@export var health: HealthComponent
@export var view_motion: ViewMotionComponent
@export var voice: VoiceComponent
## Played instead of the voice for fall damage.
@export var fall_sound: SoundData
## Where the fall sound plays, above the player's feet, in metres.
@export var sound_height: float = 1.0

func _ready() -> void:
	if !parent or !health or !view_motion or !voice or !fall_sound:
		push_error("hurt effects component is missing a reference")
		return
	health.damaged.connect(_on_damaged)

static func find_in(node: Node) -> HurtEffectsComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HurtEffectsComponent:
			return child as HurtEffectsComponent
	return null

func _on_damaged(amount: int, kind: HealthComponent.DamageKind) -> void:
	view_motion.play_hurt(float(amount) / health.max_health)
	# At 0 the knock or the death plays its own sound. Drowning is silent.
	if health.health <= 0 or kind == HealthComponent.DamageKind.DROWN:
		return
	if kind == HealthComponent.DamageKind.FALL:
		OneShotSound.play_at(fall_sound, parent, parent.global_position + Vector3.UP * sound_height)
	else:
		voice.play(VoiceComponent.Line.HURT)
