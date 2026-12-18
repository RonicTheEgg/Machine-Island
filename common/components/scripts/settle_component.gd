class_name SettleComponent extends Node
## Freezes a body once it has come to rest. Bodies in a pile keep shaking by a
## few millimetres and keep each other awake. Every peer, because every peer
## simulates items by itself; ItemSync sends where they came to rest.

## Every peer.
signal settled

const GROUP: StringName = &"settling_bodies"
# Bodies this close may be resting on one that is gone, in metres.
const WAKE_DISTANCE: float = 2.0

@export var parent: RigidBody3D
## Time between two looks at the body.
@export_range(0.1, 5.0, 0.1, "suffix:s") var interval: float = 0.5
## Moving less than this between two looks counts as resting, in metres.
@export var max_distance: float = 0.01
## Same, for turning, in degrees.
@export var max_turn: float = 1.5
## Faster bodies are not at rest, even in the same place as last time, in m/s.
@export var max_speed: float = 0.5

var _last: Transform3D = Transform3D.IDENTITY
var _wait_left: float = 0.0

func _ready() -> void:
	set_physics_process(false)
	if !parent:
		push_error("settle component is missing its parent")
		return
	add_to_group(GROUP)
	tree_exiting.connect(_wake_neighbours)
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_wait_left = interval
	var now := parent.global_transform
	var turn := _last.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion())
	if now.origin.distance_to(_last.origin) < max_distance and turn < deg_to_rad(max_turn) and parent.linear_velocity.length() < max_speed:
		stop()
		settled.emit()
	_last = now

static func find_in(node: Node) -> SettleComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is SettleComponent:
			return child as SettleComponent
	return null

## Every peer. Freezes the body where it is, without the signal.
func stop() -> void:
	parent.linear_velocity = Vector3.ZERO
	parent.angular_velocity = Vector3.ZERO
	parent.freeze = true
	set_physics_process(false)

## Every peer. Lets the body move again until it has settled.
func wake() -> void:
	parent.freeze = false
	parent.sleeping = false
	_wait_left = interval
	set_physics_process(true)

# This body is leaving, so the ones that lay on it have to fall.
func _wake_neighbours() -> void:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other := node as SettleComponent
		if other != self and !other.parent.is_queued_for_deletion() and other.parent.collision_layer != 0 and other.parent.is_inside_tree() and other.parent.global_position.distance_to(parent.global_position) < WAKE_DISTANCE:
			other.wake()
