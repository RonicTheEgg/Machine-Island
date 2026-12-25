@tool
class_name Terrain extends Node3D
## Builds the island that its shape describes: the ground in chunks with one
## collision shape, an ocean plane, and trees and grass streamed around the camera.
## Editor and every peer; the shape comes from the world seed, so nothing else is
## synced.

## The terrain got a new shape, so everything standing on it has to move.
signal shape_changed
## Other trees grow now, or in other places.
signal trees_changed
## The real trees of a cell exist now, or are gone again because it is far away.
signal tree_chunk_built(cell : Vector2i)
signal tree_chunk_freed(cell : Vector2i)
## A tree was cut down.
signal tree_removed(id : Vector3i)

## Map size in meters, sea included. Has to be a multiple of every chunk size.
const MAP_SIZE : float = 1536.0
## The ground is a grid of squares of this size, each made of two flat triangles.
const CELL_SIZE : float = 4.0

# The ground always exists as a whole, in chunks so that only the visible ones are
# drawn. Trees and grass are split into smaller chunks that are built around the
# camera as it moves, and removed again when they are far away.
const GROUND_ROOT : String = "GroundChunks"
const GRASS_ROOT : String = "GrassChunks"
const TREE_ROOT : String = "TreeChunks"
const GROUND_CHUNK_SIZE : float = 128.0
const GRASS_CHUNK_SIZE : float = 16.0
const TREE_CHUNK_SIZE : float = 32.0
const GRASS_FADE_MARGIN : float = 10.0
const CHUNK_UPDATE_INTERVAL : float = 0.1
const GRASS_CHUNKS_PER_UPDATE : int = 4
const TREE_CHUNKS_PER_UPDATE : int = 2
# The ground's normal map repeats after this many meters.
const GROUND_TEXTURE_SIZE : float = 512.0

## Coast, hills, mountains, lakes and forests.
@export var shape : IslandShape:
	set(new_shape):
		if shape and shape.changed.is_connected(_on_shape_edited):
			shape.changed.disconnect(_on_shape_edited)
		shape = new_shape
		if shape:
			shape.changed.connect(_on_shape_edited)
		_on_shape_edited()

## The small islands around it. Optional.
@export var isolated_islands : IsolatedIslands:
	set(new_islands):
		if isolated_islands and isolated_islands.changed.is_connected(_on_shape_edited):
			isolated_islands.changed.disconnect(_on_shape_edited)
		isolated_islands = new_islands
		if isolated_islands:
			isolated_islands.changed.connect(_on_shape_edited)
		_on_shape_edited()

## A ShaderMaterial that uses terrain.gdshader.
@export var ground_material : Material:
	set(new_material):
		ground_material = new_material
		for chunk : MeshInstance3D in _get_ground_chunks():
			chunk.material_override = ground_material

## Shadows from the terrain itself are expensive on a big map and rarely
## visible. Trees and grass still cast shadows onto the terrain either way.
@export var terrain_casts_shadow : bool = false:
	set(new_value):
		terrain_casts_shadow = new_value
		for chunk : MeshInstance3D in _get_ground_chunks():
			chunk.cast_shadow = _get_ground_shadow()

@export_group("Water")

## Height of the water. The shape's heights are measured from here.
@export var sea_level : float = 0.0:
	set(new_level):
		sea_level = new_level
		_on_shape_edited()

## Trees and grass stay at least this far above sea level (keeps the beach bare).
@export var beach_height : float = 1.5:
	set(new_height):
		beach_height = new_height
		_forget_trees()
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
		_forget_trees()

## Trees on 100 x 100 m of forest. Meadows have fewer, see the shape.
@export_range(0, 400, 5) var trees_per_hectare : int = 120:
	set(new_count):
		trees_per_hectare = new_count
		_forget_trees()

## How far from the camera trees exist, in meters. FarTreesComponent draws the rest.
@export_range(40.0, 500.0, 10.0) var tree_view_distance : float = 160.0:
	set(new_distance):
		tree_view_distance = new_distance
		clear_trees()

## Left behind by a tree that was cut down. Scaled like the tree.
@export var stump_scene : PackedScene

@export var tree_seed : int = 0:
	set(new_seed):
		tree_seed = new_seed
		_forget_trees()

## Trees only spawn between these two heights.
@export var tree_min_height : float = -128.0:
	set(new_min):
		tree_min_height = new_min
		_forget_trees()

@export var tree_max_height : float = 38.0:
	set(new_max):
		tree_max_height = new_max
		_forget_trees()

## 1.0 = only perfectly flat ground, lower values allow steeper slopes.
@export_range(0.0, 1.0, 0.01) var tree_min_flatness : float = 0.85:
	set(new_flatness):
		tree_min_flatness = new_flatness
		_forget_trees()

@export var tree_scale_range : Vector2 = Vector2(0.8, 1.3):
	set(new_range):
		tree_scale_range = new_range
		_forget_trees()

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
		clear_grass()

## How far from the camera grass is drawn, in meters.
@export_range(20.0, 200.0, 5.0) var grass_view_distance : float = 80.0:
	set(new_distance):
		grass_view_distance = new_distance
		clear_grass()

@export var grass_seed : int = 0:
	set(new_seed):
		grass_seed = new_seed
		clear_grass()

## Grass only spawns between these two heights.
@export var grass_min_height : float = -128.0:
	set(new_min):
		grass_min_height = new_min
		clear_grass()

@export var grass_max_height : float = 38.0:
	set(new_max):
		grass_max_height = new_max
		clear_grass()

## 1.0 = only perfectly flat ground, lower values allow steeper slopes.
@export_range(0.0, 1.0, 0.01) var grass_min_flatness : float = 0.8:
	set(new_flatness):
		grass_min_flatness = new_flatness
		clear_grass()

@export var grass_scale_range : Vector2 = Vector2(0.6, 1.2):
	set(new_range):
		grass_scale_range = new_range
		clear_grass()

## Takes a position (x and z, relative to the terrain) and returns false where no
## grass should grow. ForageFieldComponent keeps small plants visible with it.
var grass_filter : Callable = Callable()

var _chunk_timer : float = 0.0
var _grass_tuft_mesh : ArrayMesh
# Height of every corner of the grid, row by row. Empty until it is needed.
var _heights : PackedFloat32Array = PackedFloat32Array()
var _is_rebuild_queued : bool = false
# Filled when a cell is needed. Everyone gets the same array, so don't change it.
var _trees_by_cell : Dictionary[Vector2i, Array] = {}
# Ids of trees that were cut down. Filled at runtime by HarvestRegistryComponent.
var _removed_trees : Dictionary[Vector3i, bool] = {}

func _ready() -> void:
	rebuild()

func _process(delta : float) -> void:
	_chunk_timer += delta
	if _chunk_timer < CHUNK_UPDATE_INTERVAL:
		return
	_chunk_timer = 0.0
	update_chunks()

## Height of the ground, as it is drawn and stood on.
func get_height(x : float, z : float) -> float:
	_prepare_heights()
	if _heights.is_empty():
		return 0.0
	var side : int = _get_corner_count()
	var grid_x : float = clampf((x + MAP_SIZE * 0.5) / CELL_SIZE, 0.0, side - 1.001)
	var grid_z : float = clampf((z + MAP_SIZE * 0.5) / CELL_SIZE, 0.0, side - 1.001)
	var column : int = int(grid_x)
	var row : int = int(grid_z)
	var part_x : float = grid_x - column
	var part_z : float = grid_z - row
	var corner : int = row * side + column
	var right : float = _heights[corner + 1]
	var below : float = _heights[corner + side]
	# Every square of the grid is two triangles that share the edge right-below.
	if part_x + part_z <= 1.0:
		var near : float = _heights[corner]
		return near + (right - near) * part_x + (below - near) * part_z
	var far : float = _heights[corner + side + 1]
	return far + (below - far) * (1.0 - part_x) + (right - far) * (1.0 - part_z)

## Up direction of the ground, evened out over the squares around the position.
func get_normal(x : float, z : float) -> Vector3:
	return Vector3(
		get_height(x - CELL_SIZE, z) - get_height(x + CELL_SIZE, z),
		2.0 * CELL_SIZE,
		get_height(x, z - CELL_SIZE) - get_height(x, z + CELL_SIZE),
	).normalized()

## Middle (x and y) and reach (z) of every isolated island, the largest one first.
func get_isolated_islands() -> Array[Vector3]:
	_prepare_heights()
	return isolated_islands.get_islands() if isolated_islands else ([] as Array[Vector3])

## Part of the trees that grow here: 1 in a forest, less in a meadow.
func get_tree_share(x : float, z : float) -> float:
	_prepare_heights()
	var share : float = isolated_islands.get_tree_share(x, z) if isolated_islands else -1.0
	return share if share >= 0.0 else shape.get_tree_share(x, z)

## Trees and grass must be above this height.
func get_land_floor() -> float:
	return sea_level + beach_height

## Builds the whole island again.
func rebuild() -> void:
	_is_rebuild_queued = false
	_build_ground()
	_update_collision()
	update_water()
	# The terrain shape changed, so drop the trees and grass. update_chunks()
	# rebuilds them around the camera a few chunks at a time.
	_forget_trees()
	clear_grass()
	shape_changed.emit()

func _on_shape_edited() -> void:
	_heights.clear()
	_trees_by_cell.clear()
	# Several values can change at once.
	if is_node_ready() and not _is_rebuild_queued:
		_is_rebuild_queued = true
		rebuild.call_deferred()

func _get_corner_count() -> int:
	return int(MAP_SIZE / CELL_SIZE) + 1

func _prepare_heights() -> void:
	if not _heights.is_empty() or not shape:
		return
	var side : int = _get_corner_count()
	_heights.resize(side * side)
	for row : int in side:
		var z : float = row * CELL_SIZE - MAP_SIZE * 0.5
		for column : int in side:
			_heights[row * side + column] = sea_level + shape.get_height(column * CELL_SIZE - MAP_SIZE * 0.5, z)
	if isolated_islands:
		isolated_islands.place_around(shape)
		for i : int in isolated_islands.get_islands().size():
			_raise_island(i, side)

# Lifts the sea floor around an isolated island out of the water.
func _raise_island(index : int, side : int) -> void:
	var island : Vector3 = isolated_islands.get_islands()[index]
	var reach : Vector2 = Vector2.ONE * isolated_islands.get_outer_reach(index)
	var corner : Vector2 = Vector2(island.x, island.y) + Vector2.ONE * MAP_SIZE * 0.5
	var from := Vector2i(((corner - reach) / CELL_SIZE).floor()).clampi(0, side - 1)
	var to := Vector2i(((corner + reach) / CELL_SIZE).ceil()).clampi(0, side - 1)
	for row : int in range(from.y, to.y + 1):
		for column : int in range(from.x, to.x + 1):
			var height : float = sea_level + isolated_islands.get_height(index,
				column * CELL_SIZE - MAP_SIZE * 0.5, row * CELL_SIZE - MAP_SIZE * 0.5)
			_heights[row * side + column] = maxf(_heights[row * side + column], height)

func _get_ground_shadow() -> GeometryInstance3D.ShadowCastingSetting:
	if terrain_casts_shadow:
		return GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _get_ground_chunks() -> Array[Node]:
	var root : Node = get_node_or_null(GROUND_ROOT)
	return root.get_children() if root else []

# Created in code with no owner, like all chunks, so it isn't saved into the scene.
func _build_ground() -> void:
	clear_chunks(GROUND_ROOT)
	_prepare_heights()
	if _heights.is_empty():
		return
	var root := Node3D.new()
	root.name = GROUND_ROOT
	add_child(root)
	var squares : int = int(GROUND_CHUNK_SIZE / CELL_SIZE)
	var triangles : PackedInt32Array = _get_chunk_triangles(squares)
	var chunks : int = int(MAP_SIZE / GROUND_CHUNK_SIZE)
	for chunk_z : int in chunks:
		for chunk_x : int in chunks:
			var chunk := MeshInstance3D.new()
			chunk.name = "chunk_%d_%d" % [chunk_x, chunk_z]
			chunk.mesh = _build_ground_mesh(chunk_x * squares, chunk_z * squares, squares, triangles)
			chunk.material_override = ground_material
			chunk.cast_shadow = _get_ground_shadow()
			root.add_child(chunk)

func _build_ground_mesh(first_column : int, first_row : int, squares : int, triangles : PackedInt32Array) -> ArrayMesh:
	var side : int = _get_corner_count()
	var count : int = (squares + 1) * (squares + 1)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tangents := PackedFloat32Array()
	vertices.resize(count)
	normals.resize(count)
	uvs.resize(count)
	tangents.resize(count * 4)
	var i : int = 0
	for row : int in range(first_row, first_row + squares + 1):
		var above : int = maxi(row - 1, 0) * side
		var below : int = mini(row + 1, side - 1) * side
		var z : float = row * CELL_SIZE - MAP_SIZE * 0.5
		for column : int in range(first_column, first_column + squares + 1):
			var x : float = column * CELL_SIZE - MAP_SIZE * 0.5
			var slope_x : float = _heights[row * side + maxi(column - 1, 0)] - _heights[row * side + mini(column + 1, side - 1)]
			var slope_z : float = _heights[above + column] - _heights[below + column]
			vertices[i] = Vector3(x, _heights[row * side + column], z)
			normals[i] = Vector3(slope_x, 2.0 * CELL_SIZE, slope_z).normalized()
			var tangent : Vector3 = Vector3(2.0 * CELL_SIZE, -slope_x, 0.0).normalized()
			tangents[4 * i] = tangent.x
			tangents[4 * i + 1] = tangent.y
			tangents[4 * i + 2] = tangent.z
			tangents[4 * i + 3] = 1.0
			uvs[i] = Vector2(x, z) / GROUND_TEXTURE_SIZE
			i += 1
	var arrays : Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = triangles
	var chunk_mesh := ArrayMesh.new()
	chunk_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return chunk_mesh

# The same for every chunk. get_height() depends on where the squares are split.
func _get_chunk_triangles(squares : int) -> PackedInt32Array:
	var triangles := PackedInt32Array()
	for row : int in squares:
		for column : int in squares:
			var near : int = row * (squares + 1) + column
			var below : int = near + squares + 1
			triangles.append_array([near, near + 1, below, near + 1, below + 1, below])
	return triangles

func _update_collision() -> void:
	var body : StaticBody3D = get_node_or_null("StaticBody3D")
	if not body:
		push_error("no static body found in terrain")
		return
	var col : CollisionShape3D = body.get_node_or_null("CollisionShape3D")
	if not col:
		col = CollisionShape3D.new()
		col.name = "CollisionShape3D"
		body.add_child(col)
	if _heights.is_empty():
		col.shape = null
		return
	# A height map has a point every meter, so it is scaled up, heights included.
	var map := HeightMapShape3D.new()
	map.map_width = _get_corner_count()
	map.map_depth = _get_corner_count()
	var data : PackedFloat32Array = _heights.duplicate()
	for i : int in data.size():
		data[i] /= CELL_SIZE
	map.map_data = data
	col.shape = map
	col.scale = Vector3.ONE * CELL_SIZE

func update_water() -> void:
	var water : MeshInstance3D = get_node_or_null("Water")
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

## Drops the trees around the camera. They are built again in the same places.
func clear_trees() -> void:
	clear_chunks(TREE_ROOT)

# Works out again where trees grow.
func _forget_trees() -> void:
	_trees_by_cell.clear()
	clear_trees()
	trees_changed.emit()

func clear_grass() -> void:
	clear_chunks(GRASS_ROOT)

func chunk_center(cell : Vector2i, chunk_size : float) -> Vector2:
	return Vector2(
		-MAP_SIZE / 2.0 + (cell.x + 0.5) * chunk_size,
		-MAP_SIZE / 2.0 + (cell.y + 0.5) * chunk_size,
	)

# Runs a few times per second for both trees and grass.
func update_chunks() -> void:
	if not shape:
		return
	if grass_density > 0.0:
		stream_chunks(GRASS_ROOT, GRASS_CHUNK_SIZE, grass_view_distance + GRASS_FADE_MARGIN,
			GRASS_CHUNKS_PER_UPDATE, build_grass_chunk, false)
	if tree_scene and trees_per_hectare > 0:
		stream_chunks(TREE_ROOT, TREE_CHUNK_SIZE, tree_view_distance,
			TREE_CHUNKS_PER_UPDATE, build_tree_chunk)

## Where chunks are built around: the game camera. The editor has no game camera,
## so there everything is built around the middle of the map instead.
func get_stream_center() -> Vector2:
	var cam : Camera3D = get_viewport().get_camera_3d()
	if not cam:
		return Vector2.ZERO
	var local_cam : Vector3 = to_local(cam.global_position)
	return Vector2(local_cam.x, local_cam.z)

## Removes chunks that are too far away, then builds the nearest missing ones (a few
## per call, so there are no frame spikes). is_solid is for chunks with collision:
## the server also builds those around the other players.
func stream_chunks(root_name : String, chunk_size : float, build_distance : float,
		max_builds : int, builder : Callable, is_solid : bool = true) -> void:
	var root : Node3D = get_node_or_null(root_name)
	if not root:
		root = Node3D.new()
		root.name = root_name
		add_child(root)
	
	# x and y are the middle of an area, z is its radius.
	var camera_xz : Vector2 = get_stream_center()
	var areas : Array[Vector3] = [Vector3(camera_xz.x, camera_xz.y, build_distance)]
	# Component scripts don't run in the editor.
	if is_solid and not Engine.is_editor_hint():
		for anchor : ChunkAnchorComponent in ChunkAnchorComponent.get_active(get_tree()):
			var at : Vector3 = to_local(anchor.parent.global_position)
			areas.append(Vector3(at.x, at.z, minf(anchor.distance, build_distance)))
	
	# Remove chunks that are now far away.
	for chunk : Node3D in root.get_children():
		if _get_distance_to_areas(Vector2(chunk.position.x, chunk.position.z), areas) > chunk_size:
			root.remove_child(chunk)
			chunk.queue_free()
	
	# Find chunks inside the areas that don't exist yet, with their distance.
	var last : int = int(MAP_SIZE / chunk_size) - 1
	var missing : Dictionary[Vector2i, float] = {}
	for area : Vector3 in areas:
		var middle := Vector2(area.x, area.y)
		var reach : Vector2 = Vector2.ONE * area.z
		var from := Vector2i(((middle - reach + Vector2.ONE * MAP_SIZE * 0.5) / chunk_size).floor()).clampi(0, last)
		var to := Vector2i(((middle + reach + Vector2.ONE * MAP_SIZE * 0.5) / chunk_size).floor()).clampi(0, last)
		for cz : int in range(from.y, to.y + 1):
			for cx : int in range(from.x, to.x + 1):
				var cell := Vector2i(cx, cz)
				var distance : float = chunk_center(cell, chunk_size).distance_to(middle)
				if distance > area.z or root.has_node("chunk_%d_%d" % [cx, cz]):
					continue
				missing[cell] = minf(distance, missing.get(cell, INF))
	
	# Nearest first.
	var cells : Array[Vector2i] = missing.keys()
	cells.sort_custom(func(a : Vector2i, b : Vector2i) -> bool:
		return missing[a] < missing[b])
	for i : int in mini(cells.size(), max_builds):
		builder.call(root, cells[i])

# How far a position is outside of the nearest area. Negative inside.
func _get_distance_to_areas(at : Vector2, areas : Array[Vector3]) -> float:
	var nearest : float = INF
	for area : Vector3 in areas:
		nearest = minf(nearest, at.distance_to(Vector2(area.x, area.y)) - area.z)
	return nearest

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
	tree_removed.emit(id)
	var tree_node : Node3D = get_tree_node(id)
	if tree_node:
		tree_node.name = "fallen_tree_%d" % id.z
		_add_stump(tree_node.get_parent(), tree_node.transform)
	return tree_node

func is_tree_removed(id : Vector3i) -> bool:
	return _removed_trees.has(id)

## True while the real trees of a cell exist here.
func has_tree_chunk(cell : Vector2i) -> bool:
	return has_node("%s/chunk_%d_%d" % [TREE_ROOT, cell.x, cell.y])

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
	chunk.tree_exiting.connect(tree_chunk_freed.emit.bind(cell))
	tree_chunk_built.emit(cell)

## Where a chunk's trees are, relative to the chunk node, which sits at the
## chunk's center. Always the same for the same cell and settings.
func get_tree_transforms(cell : Vector2i) -> Array[Transform3D]:
	if not _trees_by_cell.has(cell):
		_trees_by_cell[cell] = _place_trees(cell)
	return _trees_by_cell[cell]

## True if no trunk is closer to a position than the distance. Relative to the
## terrain. Cut trees count too.
func is_clear_of_trees(at : Vector2, distance : float) -> bool:
	var corner : Vector2 = at + Vector2.ONE * MAP_SIZE * 0.5
	var from := Vector2i(((corner - Vector2.ONE * distance) / TREE_CHUNK_SIZE).floor())
	var to := Vector2i(((corner + Vector2.ONE * distance) / TREE_CHUNK_SIZE).floor())
	for cell_z : int in range(from.y, to.y + 1):
		for cell_x : int in range(from.x, to.x + 1):
			var center : Vector2 = chunk_center(Vector2i(cell_x, cell_z), TREE_CHUNK_SIZE)
			for tree : Transform3D in get_tree_transforms(Vector2i(cell_x, cell_z)):
				if at.distance_to(center + Vector2(tree.origin.x, tree.origin.z)) < distance:
					return false
	return true

func _place_trees(cell : Vector2i) -> Array[Transform3D]:
	var transforms : Array[Transform3D] = []
	if not shape:
		return transforms
	var center : Vector2 = chunk_center(cell, TREE_CHUNK_SIZE)
	
	# Seeded from the chunk's position, so a chunk always grows the same trees.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cell.x, cell.y, tree_seed))
	
	var expected : float = trees_per_hectare * TREE_CHUNK_SIZE * TREE_CHUNK_SIZE / 10000.0
	var half_chunk : float = TREE_CHUNK_SIZE / 2.0
	var min_y : float = maxf(tree_min_height, get_land_floor())
	
	# Every spot gets one try, so slopes, beaches and meadows end up with fewer.
	for i : int in int(expected + rng.randf()):
		var x : float = center.x + rng.randf_range(-half_chunk, half_chunk)
		var z : float = center.y + rng.randf_range(-half_chunk, half_chunk)
		var y : float = get_height(x, z)
		
		if y < min_y or y > tree_max_height:
			continue
		if get_normal(x, z).y < tree_min_flatness:
			continue
		if rng.randf() > get_tree_share(x, z):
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
		if grass_filter.is_valid() and not grass_filter.call(Vector2(x, z)):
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
