class_name DeathPoseComponent extends Node
## Lays the player's body down while it is dead. Every peer, visual only, except
## that a body no longer blocks other players or their aim.

# A body that teleports while it is solid sweeps the items and players it touches
# along at a huge speed, so after a respawn it stays out of the way until it moved.
const MOVED_DISTANCE: float = 0.5
# Physics steps after the move.
const SETTLE_STEPS: int = 2
# For a player who died right at its spawn spot and doesn't move, in seconds.
const MAX_WAIT: float = 1.0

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
var _body_position: Vector3 = Vector3.ZERO
var _steps_left: int = 0
var _wait_left: float = 0.0
var _played_death: bool = false

func _ready() -> void:
	set_physics_process(false)
	if !parent or !death or !held_item or !animation_tree or !animation_player or !look:
		push_error("death pose component is missing a reference")
		return
	_alive_layer = parent.collision_layer
	death.died.connect(_on_died)
	death.respawned.connect(_on_respawned)

# Only while waiting to be solid again.
func _physics_process(delta: float) -> void:
	_wait_left -= delta
	if _wait_left > 0.0 and parent.global_position.distance_to(_body_position) < MOVED_DISTANCE:
		return
	_steps_left -= 1
	if _steps_left < 0:
		set_physics_process(false)
		parent.collision_layer = _alive_layer

static func find_in(node: Node) -> DeathPoseComponent:
	return ComponentFinder.find(node, DeathPoseComponent) as DeathPoseComponent

func _on_died(_drops_items: bool) -> void:
	set_physics_process(false)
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
	# The owner moves in this same step, to other peers its position comes later.
	_body_position = parent.global_position
	_steps_left = SETTLE_STEPS
	_wait_left = 0.0 if parent.is_local else MAX_WAIT
	set_physics_process(true)
	if _played_death:
		look.active = _alive_look
	held_item.update_hand()
	animation_player.speed_scale = 1.0
	animation_player.stop()
	animation_tree.active = true
