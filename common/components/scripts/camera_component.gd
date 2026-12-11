class_name CameraComponent extends Node

@export var sensitivity : float = 0.1
@export var parent : Player

@onready var camera_root : Node3D = %CameraRoot
@onready var camera: Camera3D = %Camera3D

func _ready() -> void:
	if !parent:
		push_error("camera component is missing parent")
		return
	camera.current = parent.is_local
	if !parent.is_local:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if !parent or !parent.is_local or parent.is_inventory_open:
		return
	if event is InputEventMouseMotion:
		parent.rotate_y(deg_to_rad(-event.relative.x * sensitivity))
		camera_root.rotate_x(deg_to_rad(event.relative.y * sensitivity))
		camera_root.rotation.x = clamp(camera_root.rotation.x, deg_to_rad(-90), deg_to_rad(90))
