class_name HurtEffectsComponent extends Node
## Plays the sound of a player getting hurt on every peer, the flinch of the
## body on the other peers, and jolts the local player's camera. Follows HealthComponent, so nothing here is
## synced.

@export var parent: Player
@export var health: HealthComponent
@export var view_motion: ViewMotionComponent
@export var voice: VoiceComponent
@export var animation: AnimationComponent
## A hit that takes at least this part of the maximum health plays the big flinch.
@export_range(0.0, 1.0, 0.05) var big_hit_share: float = 0.2
## Played instead of the voice for fall damage.
@export var fall_sound: SoundData
## Where the fall sound plays, above the player's feet, in metres.
@export var sound_height: float = 1.0

func _ready() -> void:
	if !parent or !health or !view_motion or !voice or !animation or !fall_sound:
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
	# Hunger only shows on the HUD, without a jolt every few seconds.
	if kind == HealthComponent.DamageKind.HUNGER:
		return
	view_motion.play_hurt(float(amount) / health.max_health)
	# At 0 the knock or the death plays its own sound. Drowning is silent.
	if health.health <= 0 or kind == HealthComponent.DamageKind.DROWN:
		return
	if kind == HealthComponent.DamageKind.FALL:
		OneShotSound.play_at(fall_sound, parent, parent.global_position + Vector3.UP * sound_height)
	else:
		voice.play(VoiceComponent.Line.HURT)
	if kind == HealthComponent.DamageKind.HIT and _can_flinch():
		animation.play_hit(float(amount) / health.max_health >= big_hit_share)

# Not for the local player, because the flinch bends the head into the camera
# (the jolt shows the hit instead). The upper body is busy while carrying
# someone, and swimming has its own pose.
func _can_flinch() -> bool:
	return !parent.is_local and !parent.is_dead and !parent.is_knocked and !parent.is_carrying and !parent.is_swimming
