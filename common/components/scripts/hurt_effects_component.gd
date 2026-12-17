class_name HurtEffectsComponent extends Node
## Plays the sound of a player getting hurt on every peer, and jolts the local
## player's camera. Follows HealthComponent, so nothing here is synced.

@export var parent: Player
@export var health: HealthComponent
@export var view_motion: ViewMotionComponent
@export var hurt_sound: SoundData
## Where the sound plays, above the player's feet, in metres.
@export var sound_height: float = 2.0

func _ready() -> void:
	if !parent or !health or !view_motion or !hurt_sound:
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

func _on_damaged(amount: int) -> void:
	OneShotSound.play_at(hurt_sound, parent, parent.global_position + Vector3.UP * sound_height)
	view_motion.play_hurt(float(amount) / health.max_health)
