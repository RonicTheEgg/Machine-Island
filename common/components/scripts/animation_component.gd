class_name AnimationComponent extends Node
## Blends the run, walk and jump animations from the movement state. Only the
## peer that controls the parent computes the blend; the MultiplayerSynchronizer
## replicates the blend amounts to other peers. play_swing() plays the attack or
## punch once over the upper body, and play_hit() a flinch, on the peer that
## calls it.

const ATTACK_ANIMATION : StringName = &"attack/Attack"
const PUNCH_ANIMATION : StringName = &"punch/Punch"
## The input of HitPick in the AnimationTree for a big hit.
const BIG_HIT : StringName = &"big_head"
## The inputs of HitPick for the other hits, one is picked at random.
const HITS : Array[StringName] = [&"head", &"head_medium", &"body_1", &"body_2", &"rib", &"stomach"]

@export var parent : CharacterBody3D
@export var movement_component : MovementComponent
@export var blend_speed : float = 15.0

var run_val : float = 0.0
var walk_val : float = 0.0
var jump_val : float = 0.0

@onready var animation_tree : AnimationTree = %AnimationTree

func _process(delta : float) -> void:
	if !parent or !movement_component or !animation_tree:
		push_error("animation component is missing parent, movement component or animation tree")
		return
	if !parent.is_local:
		return
	
	# Clamped so a long frame cannot overshoot the target blend.
	var weight : float = minf(blend_speed * delta, 1.0)
	# SwimPoseComponent uses the run and walk amounts for swimming.
	if parent.is_on_floor() or parent.is_swimming or parent.is_riding:
		if movement_component.direction:
			if movement_component.sprinting:
				run_val = lerpf(run_val, 1, weight)
				walk_val = lerpf(walk_val, 0, weight)
			else:
				run_val = lerpf(run_val, 0, weight)
				walk_val = lerpf(walk_val, 1, weight)
		else:
			run_val = lerpf(run_val, 0, weight)
			walk_val = lerpf(walk_val, 0, weight)
		jump_val = lerpf(jump_val, 0, weight)
	else:
		run_val = lerpf(run_val, 0, weight)
		walk_val = lerpf(walk_val, 0, weight)
		# A flying god stands in the air.
		jump_val = lerpf(jump_val, 0.0 if parent.get(&"is_god") else 1.0, weight)
	_update_tree()

static func find_in(node: Node) -> AnimationComponent:
	return ComponentFinder.find(node, AnimationComponent) as AnimationComponent

## Every peer. Plays one swing, sped up or slowed down to last duration seconds.
func play_swing(duration : float, punch : bool) -> void:
	if !animation_tree or duration <= 0.0:
		return
	var shot : String = "Punch" if punch else "Attack"
	var animation : Animation = animation_tree.get_animation(PUNCH_ANIMATION if punch else ATTACK_ANIMATION)
	animation_tree["parameters/%sSpeed/scale" % shot] = animation.length / duration
	animation_tree["parameters/%s/request" % shot] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE

## Every peer. Plays a flinch over the upper body: the big one, or a random other.
func play_hit(big : bool) -> void:
	if !animation_tree:
		return
	animation_tree["parameters/HitPick/transition_request"] = BIG_HIT if big else HITS.pick_random()
	animation_tree["parameters/Hit/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE

func _update_tree() -> void:
	animation_tree["parameters/Run/blend_amount"] = run_val
	animation_tree["parameters/Walk/blend_amount"] = walk_val
	animation_tree["parameters/Jump/blend_amount"] = jump_val
