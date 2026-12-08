@tool
extends MeshInstance3D

const size : float = 256.0

@export_range(4, 256, 4) var resolution : int = 32:
	set(new_resolution):
		resolution = new_resolution
		update_mesh()

func update_mesh() -> void:
	var plane : PlaneMesh = PlaneMesh.new()
	plane.subdivide_depth = resolution
	plane.subdivide_width = resolution
	plane.size = Vector2(size, size)
	
	var plane_arrays := plane.get_mesh_arrays()
	var array_mesh : ArrayMesh = ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plane_arrays)
	mesh = array_mesh
