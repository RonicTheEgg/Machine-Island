class_name CrawlComponent extends Node
## Moves a knocked player slowly along the ground, the way its third-person
## camera looks. Owning peer only, in the physics step; the position is synced by
## the player's MultiplayerSynchronizer. MovementComponent rests meanwhile.

@export var parent: Player
@export var knock: KnockComponent
@export var knock_camera: KnockCameraComponent
## Keeps the body afloat in deep water.
@export var swim: SwimComponent
@export_range(0.1, 5.0, 0.1, "suffix:m/s") var crawl_speed: float = 1.0
## How fast the body turns to the crawl direction. Higher is faster.
@export var turn_speed: float = 4.0

func _ready() -> void:
	if !parent or !knock or !knock_camera or !swim:
		push_error("crawl component is missing a reference")
		set_physics_process(false)
		return
	set_physics_process(parent.is_local)

func _physics_process(delta: float) -> void:
	# A carried body follows its carrier instead (CarriedFollowComponent).
	if !parent.is_knocked or parent.is_dead or knock.carrier != null:
		return
	if !parent.is_on_floor() and !parent.is_swimming:
		parent.velocity.y -= MovementComponent.GRAVITY * delta
	var input_dir := Vector2.ZERO
	# Lying still while being revived or standing up.
	if knock.is_down() and !knock.is_paused and !parent.is_inventory_open:
		input_dir = Input.get_vector("move_right", "move_left", "move_backward", "move_forward")
	# Forward is where the camera looks; the camera sits behind its focus.
	var look := Basis(Vector3.UP, knock_camera.yaw)
	var direction := (look * Vector3(-input_dir.x, 0.0, -input_dir.y)).normalized()
	if parent.is_swimming:
		parent.velocity = swim.get_velocity(parent.velocity, direction * crawl_speed, delta)
	else:
		parent.velocity.x = direction.x * crawl_speed
		parent.velocity.z = direction.z * crawl_speed
	if direction:
		# The crawl animation has the head towards -Z, so the body's +Z points back.
		var goal := atan2(-direction.x, -direction.z)
		parent.rotation.y = lerp_angle(parent.rotation.y, goal, 1.0 - exp(-turn_speed * delta))
	parent.move_and_slide()

static func find_in(node: Node) -> CrawlComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is CrawlComponent:
			return child as CrawlComponent
	return null
