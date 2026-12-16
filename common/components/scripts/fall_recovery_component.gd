class_name FallRecoveryComponent extends Node
## Puts its RigidBody3D parent back where it started, at rest, if it falls below
## min_y (for example through a gap in the terrain collision). Runs on the server
## and in singleplayer only; clients follow the synchronized position.

## The body to watch and put back.
@export var parent : RigidBody3D
## Height below which the parent counts as lost. Keep it under the sea floor.
@export var min_y : float = -50.0

var _start_transform : Transform3D

func _ready() -> void:
	if !parent:
		push_error("No parent assigned to fall recovery component")
		set_physics_process(false)
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		set_physics_process(false)
		return
	_start_transform = parent.global_transform

func _physics_process(_delta : float) -> void:
	if parent.global_position.y >= min_y:
		return
	parent.global_transform = _start_transform
	parent.linear_velocity = Vector3.ZERO
	parent.angular_velocity = Vector3.ZERO

static func find_in(node : Node) -> FallRecoveryComponent:
	if node == null:
		return null
	for child : Node in node.find_children("*", "", true, false):
		if child is FallRecoveryComponent:
			return child as FallRecoveryComponent
	return null
