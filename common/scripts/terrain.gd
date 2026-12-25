@tool
class_name Terrain extends MeshInstance3D
## Procedural island: noise-displaced terrain mesh with trimesh collision, an
## ocean plane, and trees and grass streamed in chunks around the camera.
## Editor and every peer; generated from the world seed, so nothing else is synced.

## The terrain got a new shape, so everything standing on it has to move.
signal shape_changed

# Map size in meters. Cost depends on `resolution`, not on this, so keep
# resolution around MAP_SIZE / 4 (for example 128 for a 512 map).
const MAP_SIZE : float = 512.0

# Trees and grass are split into square chunks that are built around the
# camera as it moves, and removed again when they are far away. Only chunks
# near the camera ever exist, so a bigger map doesn't cost more per frame.
const GRASS_ROOT : String = "GrassChunks"
const TREE_ROOT : String = "TreeChunks"
const GRASS_CHUNK_SIZE : float = 16.0
const TREE_CHUNK_SIZE : float = 32.0
const GRASS_FADE_MARGIN : float = 10.0
const CHUNK_UPDATE_INTERVAL : float = 0.1
const GRASS_CHUNKS_PER_UPDATE : int = 4
const TREE_CHUNKS_PER_UPDATE : int = 2

@export_range(4, 256, 4) var resolution : int = 128:
	set(new_resolution):
		resolution = new_resolution
		if is_node_ready():
			update_mesh()

@export var noise : FastNoiseLite:
	set(new_noise):
		if noise and noise.changed.is_connected(update_mesh):
			noise.changed.disconnect(update_mesh)
		noise = new_noise
		if noise:
			noise.changed.connect(update_mesh)
		if is_node_ready():
			update_mesh()

@export_range(4.0, 128.0, 4.0) var height : float = 64:
	set(new_height):
		height = new_height
		_apply_shader_height()
		if is_node_ready():
			update_mesh()

@export_group("Performance")

## Shadows from the terrain itself are expensive on a big map and rarely
## visible. Trees and grass still cast shadows onto the terrain either way.
@export var terrain_casts_shadow : bool = false:
	set(new_value):
		terrain_casts_shadow = new_value
		apply_terrain_shadow()

@export_group("Island")

## Fades the terrain down to the sea floor towards the edges and adds an
## ocean. Turn off for the original square terrain with no water.
@export var island_enabled : bool = true:
	set(new_enabled):
		island_enabled = new_enabled
		if is_node_ready():
			update_mesh()

## How far from the center (0 = center, 1 = map edge) the land starts to
## slope down. Lower values give a smaller, rounder island.
@export_range(0.05, 0.95, 0.05) var island_falloff_start : float = 0.4:
	set(new_start):
		island_falloff_start = new_start
		if is_node_ready():
			update_mesh()

## Makes the coastline follow the terrain noise instead of a perfect circle.
@export_range(0.0, 0.5, 0.01) var island_irregularity : float = 0.12:
	set(new_irregularity):
		island_irregularity = new_irregularity
		if is_node_ready():
			update_mesh()

## Height of the water. Lower it for more land, raise it for more water.
@export var sea_level : float = 0.0:
	set(new_level):
		sea_level = new_level
		if is_node_ready():
			update_mesh()

## How far below sea level the sea floor is at the edge of the map.
@export_range(1.0, 100.0, 1.0) var island_seabed_depth : float = 20.0:
	set(new_depth):
		island_seabed_depth = new_depth
		if is_node_ready():
			update_mesh()

## Trees and grass stay at least this far above sea level (keeps the beach bare).
@export var beach_height : float = 1.5:
	set(new_height):
		beach_height = new_height
		if is_node_ready():
			clear_trees()
			clear_grass()

## A ShaderMaterial that uses water.gdshader.
@export var water_material : Material:
	set(new_material):
		water_material = new_material
		var water : MeshInstance3D = get_node_or_null("Water")
		if water:
			water.material_override = water_material

## Width of the ocean plane, in meters.
@export_range(512.0, 16384.0, 256.0) var water_size : float = 4096.0:
	set(new_size):
		water_size = new_size
		if is_node_ready():
			update_water()

@export_group("Trees")

## The tree scene to spawn (drag your tree scene .tscn here).
@export var tree_scene : PackedScene:
	set(new_scene):
		tree_scene = new_scene
		if is_node_ready():
			clear_trees()

## Total trees across the whole map. Only the ones near the camera are
## actually created, so this is cheap to raise.
@export_range(0, 20000, 50) var tree_count : int = 1200:
	set(new_count):
		tree_count = new_count
		if is_node_ready():
			clear_trees()

## How far from the camera trees exist, in meters.
@export_range(40.0, 500.0, 10.0) var tree_view_distance : float = 160.0:
	set(new_distance):
		tree_view_distance = new_distance
		if is_node_ready():
			clear_trees()

## Left behind by a tree that was cut down. Scaled like the tree.
@export var stump_scene : PackedScene

@export var tree_seed : int = 0:
	set(new_seed):
		tree_seed = new_seed
		if is_node_ready():
			clear_trees()

## Trees only spawn between these two heights.
@export var tree_min_height : float = -128.0:
	set(new_min):
		tree_min_height = new_min
		if is_node_ready():
			clear_trees()

@export var tree_max_height : float = 128.0:
	set(new_max):
		tree_max_height = new_max
		if is_node_ready():
			clear_trees()

## 1.0 = only perfectly flat ground, lower values allow steeper slopes.
@export_range(0.0, 1.0, 0.01) var tree_min_flatness : float = 0.85:
	set(new_flatness):
		tree_min_flatness = new_flatness
		if is_node_ready():
			clear_trees()

@export var tree_scale_range : Vector2 = Vector2(0.8, 1.3):
	set(new_range):
		tree_scale_range = new_range
		if is_node_ready():
			clear_trees()

@export_group("Grass")

## A ShaderMaterial that uses grass.gdshader.
@export var grass_material : Material:
	set(new_material):
		grass_material = new_material
		var root : Node = get_node_or_null(GRASS_ROOT)
		if root:
			for chunk in root.get_children():
				chunk.material_override = grass_material

## Grass tufts per square meter. Only grass near the camera is ever built
## or drawn, so this is much cheaper to raise than a map-wide count.
@export_range(0.1, 6.0, 0.1) var grass_density : float = 1.5:
	set(new_density):
		grass_density = new_density
		if is_node_ready():
			clear_grass()

## How far from the camera grass is drawn, in meters.
@export_range(20.0, 200.0, 5.0) var grass_view_distance : float = 80.0:
	set(new_distance):
		grass_view_distance = new_distance
		if is_node_ready():
			clear_grass()

@export var grass_seed : int = 0:
	set(new_seed):
		grass_seed = new_seed
		if is_node_ready():
			clear_grass()

## Grass only spawns between these two heights.
@export var grass_min_height : float = -128.0:
	set(new_min):
		grass_min_height = new_min
		if is_node_ready():
			clear_grass()

@export var grass_max_height : float = 128.0:
	set(new_max):
		grass_max_height = new_max
		if is_node_ready():
			clear_grass()

## 1.0 = only perfectly flat ground, lower values allow steeper slopes.
@export_range(0.0, 1.0, 0.01) var grass_min_flatness : float = 0.8:
	set(new_flatness):
		grass_min_flatness = new_flatness
		if is_node_ready():
			clear_grass()

@export var grass_scale_range : Vector2 = Vector2(0.6, 1.2):
	set(new_range):
		grass_scale_range = new_range
		if is_node_ready():
			clear_grass()

var _chunk_timer : float = 0.0
var _grass_tuft_mesh : ArrayMesh
# Ids of trees that were cut down. Filled at runtime by HarvestRegistryComponent.
var _removed_trees : Dictionary[Vector3i, bool] = {}

func _ready() -> void:
	_apply_shader_height()
	apply_terrain_shadow()
	update_mesh()

func _process(delta : float) -> void:
	_chunk_timer += delta
	if _chunk_timer < CHUNK_UPDATE_INTERVAL:
		return
	_chunk_timer = 0.0
	update_chunks()

func apply_terrain_shadow() -> void:
	if terrain_casts_shadow:
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func get_height(x : float, y : float) -> float:
	var n : float = noise.get_noise_2d(x, y)
	var h : float = n * height
	if island_enabled:
		# Distance from the center: 0 in the middle, 1 at the edge of the map.
		var d : float = Vector2(x, y).length() / (MAP_SIZE * 0.5)
		# Always reach the sea floor by the very edge, whatever the noise says.
		var edge : float = 1.0 - smoothstep(0.85, 1.0, d)
		# High ground pushes the coast outward, so it isn't a perfect circle.
		d -= n * island_irregularity
		var mask : float = (1.0 - smoothstep(island_falloff_start, 1.0, d)) * edge
		h = lerpf(sea_level - island_seabed_depth, h, mask)
	return h

func get_normal(x : float, y : float) -> Vector3:
	var epsilon : float = MAP_SIZE / resolution
	var normal : Vector3 = Vector3(
		(get_height(x + epsilon, y) - get_height(x - epsilon, y)) / (2.0 * epsilon),
		1.0,
		(get_height(x, y + epsilon) - get_height(x, y - epsilon)) / (2.0 * epsilon),
	)
	return normal.normalized()

## Height of the mesh itself, which is what things stand on. The mesh is a grid of
## flat triangles, so it can be a metre away from get_height() where the ground
## bends sharply. Use this for objects with a flat bottom.
func get_surface_height(x : float, y : float) -> float:
	var step : float = MAP_SIZE / (resolution + 1)
	var grid := (Vector2(x, y) + Vector2.ONE * MAP_SIZE / 2.0) / step
	var corner := grid.floor()
	var part := grid - corner
	var from := corner * step - Vector2.ONE * MAP_SIZE / 2.0
	var to := from + Vector2.ONE * step
	var right : float = get_height(to.x, from.y)
	var below : float = get_height(from.x, to.y)
	# Every square of the grid is two triangles that share the edge right-below.
	if part.x + part.y <= 1.0:
		var near : float = get_height(from.x, from.y)
		return near + (right - near) * part.x + (below - near) * part.y
	var far : float = get_height(to.x, to.y)
	return far + (below - far) * (1.0 - part.x) + (right - far) * (1.0 - part.y)

# Trees and grass must be above this height.
func get_land_floor() -> float:
	return (sea_level + beach_height) if island_enabled else -INF

func update_mesh() -> void:
	var plane : PlaneMesh = PlaneMesh.new()
	plane.subdivide_depth = resolution
	plane.subdivide_width = resolution
	plane.size = Vector2(MAP_SIZE, MAP_SIZE)
	
	var plane_arrays := plane.get_mesh_arrays()
	var vertex_array : PackedVector3Array = plane_arrays[ArrayMesh.ARRAY_VERTEX]
	var normal_array : PackedVector3Array = plane_arrays[ArrayMesh.ARRAY_NORMAL]
	var tangent_array : PackedFloat32Array = plane_arrays[ArrayMesh.ARRAY_TANGENT]
	
	for i : int in vertex_array.size():
		var vertex := vertex_array[i]
		var normal : Vector3 = Vector3.UP
		var tangent : Vector3 = Vector3.RIGHT
		if noise:
			vertex.y = get_height(vertex.x, vertex.z)
			normal = get_normal(vertex.x, vertex.z)
			tangent = normal.cross(Vector3.UP)
		vertex_array[i] = vertex
		normal_array[i] = normal
		tangent_array[4 * i] = tangent.x
		tangent_array[4 * i + 1] = tangent.y
		tangent_array[4 * i + 2] = tangent.z
	
	var array_mesh : ArrayMesh = ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plane_arrays)
	mesh = array_mesh
	update_collision()
	update_water()
	# The terrain shape changed, so drop the trees and grass. update_chunks()
	# rebuilds them around the camera a few chunks at a time.
	clear_trees()
	clear_grass()
	shape_changed.emit()

func update_collision() -> void:
	var body : StaticBody3D = get_node_or_null("StaticBody3D")
	if not body:
		push_error("no static body found in terrain")
		return
	var col : CollisionShape3D = body.get_node_or_null("CollisionShape3D")
	if not col:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		body.add_child(col)
	col.shape = mesh.create_trimesh_shape()

func update_water() -> void:
	var water : MeshInstance3D = get_node_or_null("Water")
	
	if not island_enabled:
		if water:
			remove_child(water)
			water.queue_free()
		return
	
	# Created in code with no owner, so it isn't saved into the scene file.
	if not water:
		water = MeshInstance3D.new()
		water.name = "Water"
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
	
	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2(water_size, water_size)
	water.mesh = water_plane
	water.position = Vector3(0.0, sea_level, 0.0)
	water.material_override = water_material

# ------------------------------------------------------- chunk streaming ----

func clear_chunks(root_name : String) -> void:
	# remove_child first so the name is free for the next root node.
	var root : Node = get_node_or_null(root_name)
	if root:
		remove_child(root)
		root.queue_free()

func clear_trees() -> void:
	clear_chunks(TREE_ROOT)

func clear_grass() -> void:
	clear_chunks(GRASS_ROOT)

func chunk_center(cell : Vector2i, chunk_size : float) -> Vector2:
	return Vector2(
		-MAP_SIZE / 2.0 + (cell.x + 0.5) * chunk_size,
		-MAP_SIZE / 2.0 + (cell.y + 0.5) * chunk_size,
	)

# Runs a few times per second for both trees and grass.
func update_chunks() -> void:
	if not noise or not mesh:
		return
	
	var center_xz : Vector2 = get_stream_center()
	if grass_density > 0.0:
		stream_chunks(GRASS_ROOT, GRASS_CHUNK_SIZE, grass_view_distance + GRASS_FADE_MARGIN,
			GRASS_CHUNKS_PER_UPDATE, center_xz, build_grass_chunk)
	if tree_scene and tree_count > 0:
		stream_chunks(TREE_ROOT, TREE_CHUNK_SIZE, tree_view_distance,
			TREE_CHUNKS_PER_UPDATE, center_xz, build_tree_chunk)

## Where chunks are built around: the game camera. The editor has no game camera,
## so there everything is built around the middle of the map instead.
func get_stream_center() -> Vector2:
	var cam : Camera3D = get_viewport().get_camera_3d()
	if not cam:
		return Vector2.ZERO
	var local_cam : Vector3 = to_local(cam.global_position)
	return Vector2(local_cam.x, local_cam.z)

# Removes chunks that are too far from the center, then builds the nearest
# missing ones (a few per call, so there are no frame spikes).
func stream_chunks(root_name : String, chunk_size : float, build_distance : float,
		max_builds : int, center_xz : Vector2, builder : Callable) -> void:
	var root : Node3D = get_node_or_null(root_name)
	if not root:
		root = Node3D.new()
		root.name = root_name
		add_child(root)
	
	# Remove chunks that are now far away.
	var free_distance : float = build_distance + chunk_size
	for chunk : Node3D in root.get_children():
		var chunk_xz := Vector2(chunk.position.x, chunk.position.z)
		if chunk_xz.distance_to(center_xz) > free_distance:
			root.remove_child(chunk)
			chunk.queue_free()
	
	# Find chunks inside the build radius that don't exist yet.
	var cells : int = int(MAP_SIZE / chunk_size)
	var half : float = MAP_SIZE / 2.0
	var min_x : int = maxi(0, floori((center_xz.x - build_distance + half) / chunk_size))
	var max_x : int = mini(cells - 1, floori((center_xz.x + build_distance + half) / chunk_size))
	var min_z : int = maxi(0, floori((center_xz.y - build_distance + half) / chunk_size))
	var max_z : int = mini(cells - 1, floori((center_xz.y + build_distance + half) / chunk_size))
	
	var missing : Array[Vector2i] = []
	for cz : int in range(min_z, max_z + 1):
		for cx : int in range(min_x, max_x + 1):
			var cell := Vector2i(cx, cz)
			if chunk_center(cell, chunk_size).distance_to(center_xz) > build_distance:
				continue
			if root.has_node("chunk_%d_%d" % [cx, cz]):
				continue
			missing.append(cell)
	
	# Nearest first.
	missing.sort_custom(func(a : Vector2i, b : Vector2i) -> bool:
		return chunk_center(a, chunk_size).distance_squared_to(center_xz) \
			< chunk_center(b, chunk_size).distance_squared_to(center_xz))
	for i : int in mini(missing.size(), max_builds):
		builder.call(root, missing[i])

# ---------------------------------------------------------------- trees ----

# A tree's id is its chunk cell (x, y) and its index in that chunk (z). Every
# peer generates the same trees, so the id means the same tree everywhere.

## Works for every tree on the map, also where no chunk is built.
func has_tree(id : Vector3i) -> bool:
	var cells : int = int(MAP_SIZE / TREE_CHUNK_SIZE)
	if id.x < 0 or id.y < 0 or id.z < 0 or id.x >= cells or id.y >= cells:
		return false
	return id.z < get_tree_transforms(Vector2i(id.x, id.y)).size()

## Global transform of a tree, also where no chunk is built.
func get_tree_transform(id : Vector3i) -> Transform3D:
	var center : Vector2 = chunk_center(Vector2i(id.x, id.y), TREE_CHUNK_SIZE)
	var chunk_transform := Transform3D(Basis.IDENTITY, Vector3(center.x, 0.0, center.y))
	return global_transform * chunk_transform * get_tree_transforms(Vector2i(id.x, id.y))[id.z]

## 0 for the smallest trees on this map, 1 for the largest.
func get_tree_size(id : Vector3i) -> float:
	if is_equal_approx(tree_scale_range.x, tree_scale_range.y):
		return 0.5
	var tree_scale : float = get_tree_transforms(Vector2i(id.x, id.y))[id.z].basis.get_scale().y
	return clampf(inverse_lerp(tree_scale_range.x, tree_scale_range.y, tree_scale), 0.0, 1.0)

## The standing tree, or null if it is gone or its chunk is not built here.
func get_tree_node(id : Vector3i) -> Node3D:
	return get_node_or_null("%s/chunk_%d_%d/tree_%d" % [TREE_ROOT, id.x, id.y, id.z]) as Node3D

## Replaces a tree with a stump, now and whenever its chunk is built again.
## Returns the standing tree if there is one; the caller has to free it.
func remove_tree(id : Vector3i) -> Node3D:
	_removed_trees[id] = true
	var tree_node : Node3D = get_tree_node(id)
	if tree_node:
		tree_node.name = "fallen_tree_%d" % id.z
		_add_stump(tree_node.get_parent(), tree_node.transform)
	return tree_node

## Height of the ground under a global position.
func get_ground_height(at : Vector3) -> float:
	var local : Vector3 = to_local(at)
	return to_global(Vector3(local.x, get_height(local.x, local.z), local.z)).y

func build_tree_chunk(root : Node3D, cell : Vector2i) -> void:
	var center : Vector2 = chunk_center(cell, TREE_CHUNK_SIZE)
	
	# Even an empty chunk gets a node, so it isn't rebuilt every update.
	var chunk := Node3D.new()
	chunk.name = "chunk_%d_%d" % [cell.x, cell.y]
	chunk.position = Vector3(center.x, 0.0, center.y)
	
	var transforms : Array[Transform3D] = get_tree_transforms(cell)
	for i : int in transforms.size():
		var id := Vector3i(cell.x, cell.y, i)
		if _removed_trees.has(id):
			_add_stump(chunk, transforms[i])
			continue
		var tree_node : Node3D = tree_scene.instantiate()
		tree_node.name = "tree_%d" % i
		tree_node.transform = transforms[i]
		chunk.add_child(tree_node)
		# Component scripts don't run in the editor.
		if not Engine.is_editor_hint():
			var harvestable := HarvestableComponent.find_in(tree_node)
			if harvestable:
				harvestable.id = id
	
	root.add_child(chunk)

# Where a chunk's trees are, relative to the chunk node, which sits at the
# chunk's center. Always the same for the same cell and settings.
func get_tree_transforms(cell : Vector2i) -> Array[Transform3D]:
	var center : Vector2 = chunk_center(cell, TREE_CHUNK_SIZE)
	
	# Seeded from the chunk's position, so a chunk always grows the same
	# trees even after being removed and rebuilt.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cell.x, cell.y, tree_seed))
	
	# tree_count is for the whole map, so each chunk gets its share.
	var expected : float = tree_count * (TREE_CHUNK_SIZE * TREE_CHUNK_SIZE) / (MAP_SIZE * MAP_SIZE)
	var target : int = int(expected + rng.randf())
	
	var half_chunk : float = TREE_CHUNK_SIZE / 2.0
	var min_y : float = maxf(tree_min_height, get_land_floor())
	
	var transforms : Array[Transform3D] = []
	var attempts : int = 0
	while transforms.size() < target and attempts < target * 10:
		attempts += 1
		var x : float = center.x + rng.randf_range(-half_chunk, half_chunk)
		var z : float = center.y + rng.randf_range(-half_chunk, half_chunk)
		var y : float = get_height(x, z)
		
		if y < min_y or y > tree_max_height:
			continue
		if get_normal(x, z).y < tree_min_flatness:
			continue
		
		var s : float = rng.randf_range(tree_scale_range.x, tree_scale_range.y)
		var tree_basis := Basis(Vector3.UP, rng.randf() * TAU)
		tree_basis = tree_basis.scaled(Vector3(s, s, s))
		transforms.append(Transform3D(tree_basis, Vector3(x - center.x, y, z - center.y)))
	return transforms

func _add_stump(chunk : Node, stump_transform : Transform3D) -> void:
	if not stump_scene:
		return
	var stump : Node3D = stump_scene.instantiate()
	stump.transform = stump_transform
	chunk.add_child(stump)

# ---------------------------------------------------------------- grass ----

func build_grass_chunk(root : Node3D, cell : Vector2i) -> void:
	var center : Vector2 = chunk_center(cell, GRASS_CHUNK_SIZE)
	var base_y : float = get_height(center.x, center.y)
	
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cell.x, cell.y, grass_seed))
	
	var target : int = int(GRASS_CHUNK_SIZE * GRASS_CHUNK_SIZE * grass_density)
	var half_chunk : float = GRASS_CHUNK_SIZE / 2.0
	var min_y : float = maxf(grass_min_height, get_land_floor())
	var transforms : Array[Transform3D] = []
	var attempts : int = 0
	
	while transforms.size() < target and attempts < target * 3:
		attempts += 1
		var x : float = center.x + rng.randf_range(-half_chunk, half_chunk)
		var z : float = center.y + rng.randf_range(-half_chunk, half_chunk)
		var y : float = get_height(x, z)
		
		if y < min_y or y > grass_max_height:
			continue
		if get_normal(x, z).y < grass_min_flatness:
			continue
		
		var s : float = rng.randf_range(grass_scale_range.x, grass_scale_range.y)
		var tuft_basis := Basis(Vector3.UP, rng.randf() * TAU)
		tuft_basis = tuft_basis.scaled(Vector3(s, s, s))
		# Positions are relative to the chunk node, which sits at the
		# chunk's center.
		transforms.append(Transform3D(tuft_basis, Vector3(x - center.x, y - base_y, z - center.y)))
	
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = get_grass_tuft_mesh()
	mm.instance_count = transforms.size()
	for i : int in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	
	# Even an empty chunk gets a node, so it isn't rebuilt every update.
	var chunk := MultiMeshInstance3D.new()
	chunk.name = "chunk_%d_%d" % [cell.x, cell.y]
	chunk.position = Vector3(center.x, base_y, center.y)
	chunk.multimesh = mm
	chunk.material_override = grass_material
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.visibility_range_end = grass_view_distance
	chunk.visibility_range_end_margin = GRASS_FADE_MARGIN
	chunk.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(chunk)

# One triangle per blade, 3 blades per tuft. UV.y is 0 at the base and 1 at
# the tip, which the grass shader uses for color and wind sway.
func get_grass_tuft_mesh() -> ArrayMesh:
	if _grass_tuft_mesh:
		return _grass_tuft_mesh
	
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var w : float = 0.05
	var h : float = 0.6
	for blade : int in 3:
		var blade_basis := Basis(Vector3.UP, blade * TAU / 3.0)
		var blade_offset : Vector3 = blade_basis * Vector3(0.0, 0.0, 0.1)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(blade_basis * Vector3(-w, 0.0, 0.0) + blade_offset)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(blade_basis * Vector3(w, 0.0, 0.0) + blade_offset)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(blade_basis * Vector3(0.0, h, 0.05) + blade_offset)
	
	st.generate_normals()
	_grass_tuft_mesh = st.commit()
	return _grass_tuft_mesh

# Only a ShaderMaterial has shader parameters. Any other material (or none)
# is left alone, so the setter is safe during scene load and in the editor.
func _apply_shader_height() -> void:
	var shader_material : ShaderMaterial = material_override as ShaderMaterial
	if shader_material == null:
		return
	shader_material.set_shader_parameter("height", height * 2.0)
