class_name SkinComponent extends Node

@export var mesh : MeshInstance3D
@export var skin : Material

func _ready() -> void:
	mesh.material_override = skin
