@tool
class_name SkinComponent extends Node

@export var mesh: MeshInstance3D:
	set(new_mesh):
		mesh = new_mesh
		update_skin()

@export var skin: Material:
	set(new_skin):
		skin = new_skin
		update_skin()

func _ready() -> void:
	update_skin()

static func find_in(node : Node) -> SkinComponent:
	if node == null:
		return null
	for child : Node in node.find_children("*", "", true, false):
		if child is SkinComponent:
			return child as SkinComponent
	return null

func update_skin() -> void:
	if not is_node_ready() or not is_instance_valid(mesh):
		return
		
	mesh.material_override = skin
