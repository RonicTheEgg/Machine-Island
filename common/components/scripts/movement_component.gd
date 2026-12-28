class_name MovementComponent extends Node
## Moves the parent body from input: gravity, jump, walk, sprint and swim. Runs only
## on the peer that controls the parent, in the physics step; the resulting
## position is synced to other peers by the parent's MultiplayerSynchronizer.

## Owning peer only. Emitted when the parent touches the ground after being in the
## air, with its downward speed in m/s.
signal landed(speed : float)

const GRAVITY : float = 9.8

@export var walk_speed : float = 5.0
@export var sprint_speed : float = 8.0
@export var jump_velocity : float = 7.0
@export var parent : CharacterBody3D
## Sprinting spends this. Leave empty for a body that can sprint forever.
@export var stamina : StaminaComponent
## Stamina per second of sprinting.
@export var sprint_stamina_cost : float = 10.0
## Speed with the guard up while holding sprint: a fast walk, not a sprint.
@export var guard_fast_speed : float = 6.2
## Stamina per second of that fast walk.
@export var guard_stamina_cost : float = 4.0
## Moves the body in deep water. Leave empty for a body that never swims.
@export var swim : SwimComponent
## Bushes slow the body down. Leave empty for a body that ignores them.
@export var undergrowth : UndergrowthComponent
## Speed and stamina effects, like from mushrooms. Optional.
@export var effects : StatusEffectComponent
@export_group("God mode")
@export var fly_speed : float = 15.0
@export var fly_sprint_speed : float = 40.0

var sprinting : bool = false
var air : bool = false
var speed : float
var direction : Vector3

# Set after flying and riding, so the drop at the end doesn't count as a fall.
var _soft_landing : bool = false

func _physics_process(delta : float) -> void:
	if !parent:
		push_error("no parent in movement component")
		return
	if !parent.is_local:
		return
	# CrawlComponent moves a knocked player.
	if parent.is_knocked and !parent.is_dead:
		return
	# RideComponent holds a rider in place, and the keys paddle.
	if parent.is_riding:
		direction = Vector3.ZERO
		sprinting = false
		parent.velocity = Vector3.ZERO
		_soft_landing = true
		return
	if parent.is_god and !parent.is_dead:
		_fly()
		return
	# A body on the ground stays there. Otherwise the items it drops carry it along.
	var is_swimming : bool = swim != null and parent.is_swimming
	if parent.is_dead and parent.is_on_floor() and !is_swimming:
		parent.velocity = Vector3.ZERO
		direction = Vector3.ZERO
		return
	if not parent.is_on_floor() and !is_swimming:
		parent.velocity.y -= GRAVITY * delta
	
	var is_busy : bool = parent.is_dead or parent.is_reviving or parent.is_typing
	if !is_busy and !is_swimming and Input.is_action_just_pressed("jump") and parent.is_on_floor():
		parent.velocity.y = jump_velocity
	
	var input_dir := Input.get_vector("move_right", "move_left", "move_backward", "move_forward")
	# A dead body still falls, but ignores the keys. So does a kneeling reviver,
	# and the keys are letters while the player types in the chat.
	if is_busy:
		input_dir = Vector2.ZERO
	direction = (parent.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	
	# Holding sprint while standing still costs nothing.
	sprinting = direction != Vector3.ZERO and Input.is_action_pressed("sprint") and (!stamina or stamina.can_spend())
	# A raised guard turns sprinting into a faster walk.
	var fast_guard : bool = sprinting and parent.is_blocking and !is_swimming
	if fast_guard:
		sprinting = false
	if is_swimming:
		speed = swim.sprint_speed if sprinting else swim.swim_speed
		if !parent.is_dead:
			swim.tire(sprinting, delta)
	elif fast_guard:
		speed = guard_fast_speed
		if stamina:
			stamina.drain(guard_stamina_cost * delta)
	elif sprinting:
		speed = sprint_speed
		if stamina:
			var saved : float = effects.get_strength(StatusEffectData.Kind.STAMINA) if effects else 0.0
			stamina.drain(sprint_stamina_cost * (1.0 - saved) * delta)
	else:
		speed = walk_speed
	if !is_swimming:
		speed *= _get_speed_factor()
	
	if is_swimming:
		parent.velocity = swim.get_velocity(parent.velocity, direction * speed, delta)
	elif direction:
		parent.velocity.x = direction.x * speed
		parent.velocity.z = direction.z * speed
	else:
		parent.velocity.x = move_toward(parent.velocity.x, 0, speed)
		parent.velocity.z = move_toward(parent.velocity.z, 0, speed)
	
	# Read here, because move_and_slide() stops the fall. A teleport in the air
	# resets the velocity, so it never counts as a landing.
	var was_on_floor : bool = parent.is_on_floor()
	var fall_speed : float = -parent.velocity.y
	parent.move_and_slide()
	# Deep water breaks the fall, also where the ground is right below.
	var is_soft : bool = _soft_landing or (swim != null and swim.is_in_deep_water())
	if parent.is_on_floor() or is_swimming:
		_soft_landing = false
	if !was_on_floor and parent.is_on_floor() and !is_soft:
		landed.emit(maxf(fall_speed, 0.0))

static func find_in(node: Node) -> MovementComponent:
	return ComponentFinder.find(node, MovementComponent) as MovementComponent

# No gravity, and jump and crouch go up and down. It still collides.
func _fly() -> void:
	var is_busy : bool = parent.is_reviving or parent.is_typing
	var input_dir := Vector2.ZERO
	var rise := 0.0
	if !is_busy:
		input_dir = Input.get_vector("move_right", "move_left", "move_backward", "move_forward")
		rise = Input.get_axis("crouch", "jump")
	direction = (parent.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	sprinting = false
	speed = fly_sprint_speed if !is_busy and Input.is_action_pressed("sprint") else fly_speed
	parent.velocity = (direction + Vector3.UP * rise) * speed
	_soft_landing = true
	parent.move_and_slide()

func _get_speed_factor() -> float:
	var factor : float = undergrowth.get_speed_factor() if undergrowth else 1.0
	if effects:
		factor *= 1.0 + effects.get_strength(StatusEffectData.Kind.SPEED)
	return factor
