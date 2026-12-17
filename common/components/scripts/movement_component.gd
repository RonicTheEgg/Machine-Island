class_name MovementComponent extends Node
## Moves the parent body from input: gravity, jump, walk and sprint. Runs only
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

var sprinting : bool = false
var air : bool = false
var speed : float
var direction : Vector3

func _physics_process(delta : float) -> void:
	if !parent:
		push_error("no parent in movement component")
		return
	if !parent.is_local:
		return
	# CrawlComponent moves a knocked player.
	if parent.is_knocked and !parent.is_dead:
		return
	# A body on the ground stays there. Otherwise the items it drops carry it along.
	if parent.is_dead and parent.is_on_floor():
		parent.velocity = Vector3.ZERO
		direction = Vector3.ZERO
		return
	if not parent.is_on_floor():
		parent.velocity.y -= GRAVITY * delta
	
	var is_busy : bool = parent.is_dead or parent.is_reviving
	if !is_busy and Input.is_action_just_pressed("jump") and parent.is_on_floor():
		parent.velocity.y = jump_velocity
	
	sprinting = !is_busy and Input.is_action_pressed("sprint")
	if sprinting:
		speed = sprint_speed
	else:
		speed = walk_speed
	
	var input_dir := Input.get_vector("move_right", "move_left", "move_backward", "move_forward")
	# A dead body still falls, but ignores the keys. So does a kneeling reviver.
	if is_busy:
		input_dir = Vector2.ZERO
	direction = (parent.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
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
	if !was_on_floor and parent.is_on_floor():
		landed.emit(maxf(fall_speed, 0.0))

static func find_in(node : Node) -> MovementComponent:
	if node == null:
		return null
	for child : Node in node.find_children("*", "", true, false):
		if child is MovementComponent:
			return child as MovementComponent
	return null
