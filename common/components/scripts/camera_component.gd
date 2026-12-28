class_name CameraComponent extends Node
## Turns the player with the mouse: yaw on the body, pitch on CameraRoot. Input
## runs for the local player only. Both rotations are synced by the player's
## MultiplayerSynchronizer, so other peers know where the player looks.

## Degrees per pixel the mouse moves on the screen, whatever the window size.
@export var sensitivity : float = 0.1
@export var parent : Player

var _paused : bool = false

@onready var camera_root : Node3D = %CameraRoot
@onready var camera: Camera3D = %Camera3D

func _ready() -> void:
	if !parent:
		push_error("camera component is missing parent")
		return
	camera.current = parent.is_local
	if !parent.is_local:
		return
	Events.pause_toggled.connect(_on_pause_toggled)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if !parent or !parent.is_local or parent.is_inventory_open or parent.is_typing or parent.is_dead or parent.is_knocked or _paused:
		return
	if event is InputEventMouseMotion:
		# Not relative: that is scaled by the window stretch.
		var motion := (event as InputEventMouseMotion).screen_relative
		parent.rotate_y(deg_to_rad(-motion.x * sensitivity))
		camera_root.rotate_x(deg_to_rad(motion.y * sensitivity))
		camera_root.rotation.x = clamp(camera_root.rotation.x, deg_to_rad(-90), deg_to_rad(90))

static func find_in(node: Node) -> CameraComponent:
	return ComponentFinder.find(node, CameraComponent) as CameraComponent

func _on_pause_toggled(is_paused : bool) -> void:
	_paused = is_paused
