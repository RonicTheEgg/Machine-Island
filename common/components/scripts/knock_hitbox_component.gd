class_name KnockHitboxComponent extends Node
## Turns on a big hitbox around a knocked body, so it is easy to aim at for a
## revive, a pickup or a hit, also while kneeling. Every peer. The hitbox is its
## own body on the "Player" layer (2), which only aiming rays look at, so it
## never blocks movement; the player's capsule stays small for crawling.

@export var parent: Player
@export var knock: KnockComponent
## The hitbox's shape, under a StaticBody3D child of the player.
@export var hitbox_shape: CollisionShape3D

func _ready() -> void:
	if !parent or !knock or !hitbox_shape:
		push_error("knock hitbox component is missing a reference")
		return
	hitbox_shape.disabled = true
	knock.state_changed.connect(_update.unbind(1))
	knock.carrier_changed.connect(_update.unbind(1))

static func find_in(node: Node) -> KnockHitboxComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is KnockHitboxComponent:
			return child as KnockHitboxComponent
	return null

## Every peer. The player a ray hit: the player itself, or the player whose
## hitbox it hit. null for anything else.
static func get_player(collider: Object) -> Player:
	if collider is Player:
		return collider as Player
	if collider is Node and (collider as Node).owner is Player:
		return (collider as Node).owner as Player
	return null

# Only while down on the ground; a carried or dead body isn't a target.
func _update() -> void:
	hitbox_shape.set_deferred("disabled", !(knock.is_down() and knock.carrier == null))
