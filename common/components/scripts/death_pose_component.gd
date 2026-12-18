class_name DeathPoseComponent extends Node
## Lays the player's body down while it is dead. Every peer, visual only, except
## that a body no longer blocks other players or their aim.

@export var parent: Player
@export var death: DeathComponent
@export var held_item: HeldItemComponent
@export var animation_tree: AnimationTree
@export var animation_player: AnimationPlayer
@export var look: LookModifier
@export var death_animation: StringName = &"death/Death"
## For a knocked body, which already lies or crawls: it rolls over and goes limp.
@export var limp_animation: StringName = &"limp/limp"
## Blend from the knocked pose into that, in seconds.
@export var limp_blend_time: float = 0.45

var _alive_layer: int = 0
var _alive_look: bool = false
var _played_death: bool = false

func _ready() -> void:
	if !parent or !death or !held_item or !animation_tree or !animation_player or !look:
		push_error("death pose component is missing a reference")
		return
	death.died.connect(_on_died)
	death.respawned.connect(_on_respawned)

static func find_in(node: Node) -> DeathPoseComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is DeathPoseComponent:
			return child as DeathPoseComponent
	return null

func _on_died(_drops_items: bool) -> void:
	_alive_layer = parent.collision_layer
	parent.collision_layer = 0
	held_item.update_hand()
	_played_death = !parent.is_knocked
	if !_played_death:
		# KnockPoseComponent already turned the tree off, and stops on a death.
		animation_player.speed_scale = 1.0
		animation_player.play(limp_animation, limp_blend_time)
		return
	_alive_look = look.active
	look.active = false
	# The tree blends the living poses and would overwrite the animation.
	animation_tree.active = false
	animation_player.speed_scale = 1.0
	animation_player.play(death_animation)

func _on_respawned() -> void:
	parent.collision_layer = _alive_layer
	if _played_death:
		look.active = _alive_look
	held_item.update_hand()
	animation_player.speed_scale = 1.0
	animation_player.stop()
	animation_tree.active = true
