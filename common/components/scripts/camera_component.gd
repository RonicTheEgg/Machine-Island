class_name CameraComponent extends Node

@export var sensitivity : float = 0.1
@export var parent : Node3D

@onready var camera_root : Node3D = %CameraRoot

func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if !parent:
		push_error("camera component is missing parent")

func _input(event: InputEvent) -> void:
	if !is_multiplayer_authority():
		return
	if event is InputEventMouseMotion:
		parent.rotate_y(deg_to_rad(-event.relative.x * sensitivity))
		camera_root.rotate_x(deg_to_rad(event.relative.y * sensitivity))
		camera_root.rotation.x = clamp(camera_root.rotation.x, deg_to_rad(-90), deg_to_rad(90))
