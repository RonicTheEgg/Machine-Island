@tool
class_name RockFieldComponent extends Node
## Places clusters of rocks on the island and builds the ones near the camera.
## Editor and every peer; generated from the world seed, so nothing is synced.

## A rock was added to the world. Emitted again whenever its chunk is rebuilt.
signal rock_built(id: Vector3i, rock: Node3D)

enum Zone { FOREST, HIGH, STEEP }

## Rock ids start here in z, tree ids stay below, so an id is never both.
const ID_START: int = 512
const CHUNK_ROOT: String = "RockChunks"
const CHUNK_SIZE: float = 32.0
const UPDATE_INTERVAL: float = 0.15
const CHUNKS_PER_UPDATE: int = 2
## Tries per cluster. Only a small part of the map is land, less is steep.
const CLUSTER_ATTEMPTS: int = 3000
const ROCK_ATTEMPTS: int = 12
## Steeper ground than this can't be walked on, so nobody could mine there.
const MIN_FLATNESS: float = 0.72
## The models are about 0.8 wide before scaling.
const ROCK_RADIUS: float = 0.4

@export var terrain: Terrain
## One is picked at random for every rock.
@export var rock_scenes: Array[PackedScene] = []
## Rocks on the whole island. Unlike tree_count, this is what really spawns.
@export_range(0, 2000, 10) var rock_count: int = 250:
	set(value):
		rock_count = value
		rebuild()
@export var rock_seed: int = 0:
	set(value):
		rock_seed = value
		rebuild()
## Smallest and largest rock. Size decides the hits and the drops.
@export var scale_range: Vector2 = Vector2(2.5, 4.0):
	set(value):
		scale_range = value
		rebuild()
@export_range(40.0, 500.0, 10.0, "suffix:m") var view_distance: float = 160.0

## Everything that asks is_clear() stays clear of these too. Optional.
@export var statue_field: StatueFieldComponent

@export_group("Clusters")
@export var rocks_per_cluster: Vector2i = Vector2i(2, 4):
	set(value):
		rocks_per_cluster = value
		rebuild()
@export_range(1.0, 10.0, 0.5, "suffix:m") var cluster_radius: float = 4.0:
	set(value):
		cluster_radius = value
		rebuild()
## Least distance between two clusters.
@export_range(0.0, 50.0, 1.0, "suffix:m") var cluster_spacing: float = 12.0:
	set(value):
		cluster_spacing = value
		rebuild()

## Clusters on every isolated island. They are part of the count.
@export_range(0, 20) var clusters_per_island: int = 1:
	set(value):
		clusters_per_island = value
		rebuild()

@export_group("Placement")
## Part of the clusters on high ground. The rest, without the steep ones, goes
## anywhere trees can grow.
@export_range(0.0, 1.0, 0.05) var high_share: float = 0.3:
	set(value):
		high_share = value
		rebuild()
## Part of the clusters on slopes that are too steep for trees.
@export_range(0.0, 1.0, 0.05) var steep_share: float = 0.2:
	set(value):
		steep_share = value
		rebuild()
## High ground starts at this height.
@export var high_ground: float = 3.0:
	set(value):
		high_ground = value
		rebuild()
## Free space around a tree trunk.
@export_range(0.0, 5.0, 0.1, "suffix:m") var tree_clearance: float = 1.0:
	set(value):
		tree_clearance = value
		rebuild()
## No rocks near this node (the player spawn).
@export var keep_clear: Node3D
@export_range(0.0, 50.0, 1.0, "suffix:m") var keep_clear_radius: float = 7.0

# Everything below is relative to the terrain and filled by _generate().
var _generated: bool = false
var _transforms: Dictionary[Vector3i, Transform3D] = {}
var _scenes: Dictionary[Vector3i, PackedScene] = {}
var _ids_by_cell: Dictionary[Vector2i, Array] = {}
var _tree_spots: Dictionary[Vector2i, PackedVector2Array] = {}
# Broken rocks. Filled at runtime by HarvestRegistryComponent.
var _removed: Dictionary[Vector3i, bool] = {}
var _update_timer: float = 0.0

func _ready() -> void:
	if !terrain or rock_scenes.is_empty():
		push_error("rock field component is missing a reference")
		set_process(false)
		return
	terrain.shape_changed.connect(rebuild)

func _process(delta: float) -> void:
	_update_timer += delta
	if _update_timer < UPDATE_INTERVAL or !terrain.shape:
		return
	_update_timer = 0.0
	terrain.stream_chunks(CHUNK_ROOT, CHUNK_SIZE, view_distance, CHUNKS_PER_UPDATE, _build_chunk)

static func find_in(node: Node) -> RockFieldComponent:
	return ComponentFinder.find(node, RockFieldComponent) as RockFieldComponent

static func is_rock_id(id: Vector3i) -> bool:
	return id.z >= ID_START

## Drops all rocks, so they are placed again with the current settings.
func rebuild() -> void:
	_generated = false
	if is_node_ready() and terrain:
		terrain.clear_chunks(CHUNK_ROOT)

## Works for every rock on the map, also where no chunk is built.
func has_rock(id: Vector3i) -> bool:
	_generate()
	return _transforms.has(id)

## Global transform of a rock, also where no chunk is built.
func get_rock_transform(id: Vector3i) -> Transform3D:
	_generate()
	return terrain.global_transform * _transforms[id]

## 0 for the smallest rocks, 1 for the largest.
func get_rock_size(id: Vector3i) -> float:
	_generate()
	if is_equal_approx(scale_range.x, scale_range.y):
		return 0.5
	var rock_scale := _transforms[id].basis.get_scale().y
	return clampf(inverse_lerp(scale_range.x, scale_range.y, rock_scale), 0.0, 1.0)

## The rock, or null if it is gone or its chunk is not built here.
func get_rock_node(id: Vector3i) -> Node3D:
	if !has_rock(id):
		return null
	var cell := _get_cell(_transforms[id].origin)
	return terrain.get_node_or_null("%s/chunk_%d_%d/%s" % [CHUNK_ROOT, cell.x, cell.y, _get_rock_name(id)]) as Node3D

## True if a circle (relative to the terrain) touches no rock, tree trunk or statue. For
## other things that are placed on the island.
func is_clear(at: Vector2, radius: float) -> bool:
	_generate()
	var cell := _get_cell(Vector3(at.x, 0.0, at.y))
	for y: int in range(cell.y - 1, cell.y + 2):
		for x: int in range(cell.x - 1, cell.x + 2):
			for id: Vector3i in _ids_by_cell.get(Vector2i(x, y), []):
				var rock := _transforms[id]
				var distance := radius + rock.basis.get_scale().x * ROCK_RADIUS
				if at.distance_to(Vector2(rock.origin.x, rock.origin.z)) < distance:
					return false
	return _is_clear_of_others(at, radius)

## Keeps a rock from being built again. Returns the rock if there is one; the
## caller has to free it.
func remove_rock(id: Vector3i) -> Node3D:
	_removed[id] = true
	var rock := get_rock_node(id)
	if rock:
		rock.name = "broken_" + rock.name
	return rock

func _get_rock_name(id: Vector3i) -> String:
	return "rock_%d_%d" % [id.x, id.z - ID_START]

func _get_cell(at: Vector3) -> Vector2i:
	var half := Terrain.MAP_SIZE / 2.0
	return Vector2i(floori((at.x + half) / CHUNK_SIZE), floori((at.z + half) / CHUNK_SIZE))

func _build_chunk(root: Node3D, cell: Vector2i) -> void:
	_generate()
	var center := terrain.chunk_center(cell, CHUNK_SIZE)
	# Even an empty chunk gets a node, so it isn't rebuilt every update.
	var chunk := Node3D.new()
	chunk.name = "chunk_%d_%d" % [cell.x, cell.y]
	chunk.position = Vector3(center.x, 0.0, center.y)
	root.add_child(chunk)
	for id: Vector3i in _ids_by_cell.get(cell, []):
		if _removed.has(id):
			continue
		var rock := _scenes[id].instantiate() as Node3D
		rock.name = _get_rock_name(id)
		rock.transform = _transforms[id].translated(-chunk.position)
		chunk.add_child(rock)
		# Component scripts don't run in the editor.
		if Engine.is_editor_hint():
			continue
		var harvestable := HarvestableComponent.find_in(rock)
		if harvestable:
			harvestable.id = id
		rock_built.emit(id, rock)

# Places every rock once. An id is the cluster (x) and the rock in it (z). Each
# cluster has its own random numbers, so one rock that ends up different on
# another computer can't shift all the others.
func _generate() -> void:
	if _generated:
		return
	_generated = true
	_transforms.clear()
	_scenes.clear()
	_ids_by_cell.clear()
	_tree_spots.clear()
	if !terrain or !terrain.shape or rock_scenes.is_empty():
		return
	var centers: Array[Vector2] = []
	var islands := terrain.get_isolated_islands()
	# Every cluster places at least one rock, unless the island is full.
	for cluster: int in rock_count:
		if _transforms.size() >= rock_count:
			break
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector2i(cluster, rock_seed))
		# The first clusters go to the isolated islands.
		var island := islands[cluster % islands.size()] if cluster < islands.size() * clusters_per_island else Vector3.ZERO
		var center := _find_cluster_center(rng, centers, island)
		if !center.is_finite():
			center = _find_cluster_center(rng, centers, Vector3.ZERO)
		if center.is_finite():
			centers.append(center)
			_place_cluster(cluster, center, rng)
	_tree_spots.clear()

# On one island (middle and reach), or anywhere if its reach is 0.
func _find_cluster_center(rng: RandomNumberGenerator, centers: Array[Vector2], island: Vector3) -> Vector2:
	var zone := Zone.FOREST if island.z > 0.0 else _pick_zone(rng.randf())
	var half := Terrain.MAP_SIZE / 2.0
	for attempt: int in CLUSTER_ATTEMPTS:
		var at := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		if island.z > 0.0:
			at = Vector2(island.x, island.y) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * island.z
		if _is_in_zone(at, zone) and _is_far_from(at, centers, cluster_spacing):
			return at
	return Vector2.INF

func _pick_zone(roll: float) -> Zone:
	if roll < steep_share:
		return Zone.STEEP
	return Zone.HIGH if roll < steep_share + high_share else Zone.FOREST

func _is_in_zone(at: Vector2, zone: Zone) -> bool:
	var height := terrain.get_height(at.x, at.y)
	if height < terrain.get_land_floor():
		return false
	var flatness := terrain.get_normal(at.x, at.y).y
	if flatness < MIN_FLATNESS:
		return false
	match zone:
		Zone.HIGH:
			return height >= high_ground
		Zone.STEEP:
			return flatness < terrain.tree_min_flatness
	return flatness >= terrain.tree_min_flatness

func _is_far_from(at: Vector2, others: Array[Vector2], distance: float) -> bool:
	for other: Vector2 in others:
		if at.distance_squared_to(other) < distance * distance:
			return false
	return true

func _place_cluster(cluster: int, center: Vector2, rng: RandomNumberGenerator) -> void:
	var placed: Array[Vector2] = []
	for i: int in rng.randi_range(rocks_per_cluster.x, rocks_per_cluster.y):
		for attempt: int in ROCK_ATTEMPTS:
			var offset := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * cluster_radius
			var rock_scale := rng.randf_range(scale_range.x, scale_range.y)
			var yaw := rng.randf() * TAU
			var scene := rock_scenes[rng.randi() % rock_scenes.size()]
			var at := center + offset
			if !_is_free(at, rock_scale * ROCK_RADIUS) or !_is_far_from(at, placed, rock_scale * 0.7):
				continue
			placed.append(at)
			_add_rock(Vector3i(cluster, 0, ID_START + i), at, rock_scale, yaw, scene)
			break

func _is_free(at: Vector2, radius: float) -> bool:
	if terrain.get_height(at.x, at.y) < terrain.get_land_floor():
		return false
	if keep_clear:
		var clear_at := terrain.to_local(keep_clear.global_position)
		if at.distance_to(Vector2(clear_at.x, clear_at.z)) < keep_clear_radius + radius:
			return false
	return _is_clear_of_others(at, radius)

func _is_clear_of_others(at: Vector2, radius: float) -> bool:
	return _is_clear_of_trees(at, radius) and (!statue_field or statue_field.is_clear(at, radius))

func _is_clear_of_trees(at: Vector2, radius: float) -> bool:
	var distance := radius + tree_clearance
	var tree_size := Terrain.TREE_CHUNK_SIZE
	var half := Terrain.MAP_SIZE / 2.0
	var from := Vector2i(((at - Vector2.ONE * distance + Vector2.ONE * half) / tree_size).floor())
	var to := Vector2i(((at + Vector2.ONE * distance + Vector2.ONE * half) / tree_size).floor())
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			for tree: Vector2 in _get_tree_spots(Vector2i(x, y)):
				if at.distance_to(tree) < distance:
					return false
	return true

func _get_tree_spots(cell: Vector2i) -> PackedVector2Array:
	if !_tree_spots.has(cell):
		var center := terrain.chunk_center(cell, Terrain.TREE_CHUNK_SIZE)
		var spots := PackedVector2Array()
		for tree: Transform3D in terrain.get_tree_transforms(cell):
			spots.append(center + Vector2(tree.origin.x, tree.origin.z))
		_tree_spots[cell] = spots
	return _tree_spots[cell]

func _add_rock(id: Vector3i, at: Vector2, rock_scale: float, yaw: float, scene: PackedScene) -> void:
	# Lies flat on the slope and a little in the ground, so no edge floats.
	var up := terrain.get_normal(at.x, at.y)
	var rock_basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	var origin := Vector3(at.x, terrain.get_height(at.x, at.y), at.y) - up * 0.05 * rock_scale
	_transforms[id] = Transform3D(rock_basis.scaled(Vector3.ONE * rock_scale), origin)
	_scenes[id] = scene
	var cell := _get_cell(origin)
	if !_ids_by_cell.has(cell):
		_ids_by_cell[cell] = []
	_ids_by_cell[cell].append(id)
