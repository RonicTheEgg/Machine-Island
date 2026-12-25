@tool
class_name GraveFieldComponent extends Node
## Places small graveyards and lone graves on the island, builds the ones near the
## camera, and finds where zombies come out of the ground. Editor and every peer;
## generated from the world seed, so nothing is synced.

const GROUP: StringName = &"grave_field"
const CHUNK_ROOT: String = "GraveChunks"
const CHUNK_SIZE: float = 32.0
const UPDATE_INTERVAL: float = 0.15
const CHUNKS_PER_UPDATE: int = 2
const SITE_ATTEMPTS: int = 3000
const LONE_ATTEMPTS: int = 300
const ISLAND_ATTEMPTS: int = 200
const SPOT_ATTEMPTS: int = 40
## Distance between the points that decide how a grave lies, from its middle.
const SLOPE_SAMPLE: float = 1.0
## Room a grave needs, from its middle, in metres.
const GRAVE_RADIUS: float = 2.0
## Graves stand this far behind the middle of their bed, before scaling.
const STONE_OFFSET: float = -0.72

@export var terrain: Terrain
## Graves stay clear of rocks and tree trunks.
@export var rock_field: RockFieldComponent
## Graves stay clear of boxes and barrels.
@export var loot_field: LootFieldComponent
## The base of every grave: a StaticBody3D with a CollisionShape3D for the stone.
@export var grave_scene: PackedScene
## Headstones, one picked for every grave.
@export var stone_scenes: Array[PackedScene] = []
## The ground in front of the stone, one picked for most graves.
@export var bed_scenes: Array[PackedScene] = []
@export var grave_seed: int = 0:
	set(value):
		grave_seed = value
		rebuild()
@export_range(40.0, 500.0, 10.0, "suffix:m") var view_distance: float = 140.0
## Scale of the Kenney models.
@export_range(0.5, 10.0, 0.1) var model_scale: float = 3.0:
	set(value):
		model_scale = value
		rebuild()

@export_group("Graveyards")
@export_range(0, 50) var graveyard_count: int = 5:
	set(value):
		graveyard_count = value
		rebuild()
@export var graves_per_graveyard: Vector2i = Vector2i(4, 10):
	set(value):
		graves_per_graveyard = value
		rebuild()
## Graves in one row, at most.
@export_range(1, 10) var row_length: int = 4:
	set(value):
		row_length = value
		rebuild()
## Space between two graves of a row (x) and between two rows (y), in metres.
@export var spacing: Vector2 = Vector2(3.2, 5.2):
	set(value):
		spacing = value
		rebuild()
## Least distance between two graveyards, and from a graveyard to a lone grave.
@export_range(0.0, 200.0, 1.0, "suffix:m") var site_spacing: float = 40.0:
	set(value):
		site_spacing = value
		rebuild()

@export_group("Lone graves")
@export_range(0, 200) var lone_graves: int = 12:
	set(value):
		lone_graves = value
		rebuild()
## Part of the graves that get a bed in front of the stone.
@export_range(0.0, 1.0, 0.05) var bed_share: float = 0.85:
	set(value):
		bed_share = value
		rebuild()

@export_group("Isolated islands")
## Every isolated island gets a graveyard with this many, on top of the others.
@export var graves_per_island: Vector2i = Vector2i(2, 5):
	set(value):
		graves_per_island = value
		rebuild()

@export_group("Placement")
## Graves need ground at least this flat. 1 is perfectly flat.
@export_range(0.0, 1.0, 0.01) var min_flatness: float = 0.9:
	set(value):
		min_flatness = value
		rebuild()
## Zombies need ground at least this flat to come out of it.
@export_range(0.0, 1.0, 0.01) var spawn_flatness: float = 0.75
## Least height above the beach.
@export_range(0.0, 10.0, 0.1, "suffix:m") var beach_clearance: float = 0.5:
	set(value):
		beach_clearance = value
		rebuild()
## Nothing near this node (the player spawn).
@export var keep_clear: Node3D
@export_range(0.0, 100.0, 1.0, "suffix:m") var keep_clear_radius: float = 25.0

# Relative to the terrain, filled by _generate().
var _generated: bool = false
var _transforms: Array[Transform3D] = []
var _stones: PackedInt32Array = PackedInt32Array()
## -1 for a grave without a bed.
var _beds: PackedInt32Array = PackedInt32Array()
var _ids_by_cell: Dictionary[Vector2i, Array] = {}
var _update_timer: float = 0.0

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if !terrain or !rock_field or !loot_field or !grave_scene or stone_scenes.is_empty():
		push_error("grave field component is missing a reference")
		set_process(false)
		return
	terrain.shape_changed.connect(rebuild)

func _process(delta: float) -> void:
	_update_timer += delta
	if _update_timer < UPDATE_INTERVAL or !terrain.shape:
		return
	_update_timer = 0.0
	terrain.stream_chunks(CHUNK_ROOT, CHUNK_SIZE, view_distance, CHUNKS_PER_UPDATE, _build_chunk)

static func find_in(node: Node) -> GraveFieldComponent:
	return ComponentFinder.find(node, GraveFieldComponent) as GraveFieldComponent

## The graves of the loaded level, or null in a level without any. For things
## that are not part of the level (the zombie spawner).
static func find_for(node: Node) -> GraveFieldComponent:
	if node == null or !node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(GROUP) as GraveFieldComponent

## Drops all graves, so they are placed again with the current settings.
func rebuild() -> void:
	_generated = false
	if is_node_ready() and terrain:
		terrain.clear_chunks(CHUNK_ROOT)

## Every peer. How many graves the island has.
func get_grave_count() -> int:
	_generate()
	return _transforms.size()

## Every peer. Global transform of a grave's middle (where its bed is), also
## where no chunk is built.
func get_grave_transform(index: int) -> Transform3D:
	_generate()
	return terrain.global_transform * _transforms[index]

## Server. A place where a zombie can come out of the ground, between the two
## distances from around: a grave with the chance grave_share if one is in range,
## otherwise open ground. Vector3.INF if there is none.
func find_spawn_spot(around: Vector3, min_distance: float, max_distance: float, grave_share: float, rng: RandomNumberGenerator) -> Vector3:
	_generate()
	var local := terrain.to_local(around)
	var center := Vector2(local.x, local.z)
	if rng.randf() < grave_share:
		var graves: Array[int] = []
		for index: int in _transforms.size():
			var origin := _transforms[index].origin
			var distance := center.distance_to(Vector2(origin.x, origin.z))
			if distance >= min_distance and distance <= max_distance:
				graves.append(index)
		if !graves.is_empty():
			return get_grave_transform(graves[rng.randi() % graves.size()]).origin
	var half := Terrain.MAP_SIZE / 2.0
	for attempt: int in SPOT_ATTEMPTS:
		var at := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(min_distance, max_distance)
		if absf(at.x) > half or absf(at.y) > half:
			continue
		if _is_ground_ok(at, spawn_flatness) and rock_field.is_clear(at, 1.0) and loot_field.is_clear(at, 1.0):
			return terrain.to_global(Vector3(at.x, terrain.get_height(at.x, at.y), at.y))
	return Vector3.INF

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
	for index: int in _ids_by_cell.get(cell, []):
		chunk.add_child(_build_grave(index, chunk.position))

func _build_grave(index: int, chunk_position: Vector3) -> Node3D:
	var grave := grave_scene.instantiate() as Node3D
	grave.name = "grave_%d" % index
	grave.transform = _transforms[index].translated(-chunk_position)
	var body := grave.get_node("StaticBody3D") as StaticBody3D
	var stone := stone_scenes[_stones[index]].instantiate() as Node3D
	stone.name = "Stone"
	stone.transform = Transform3D(Basis.from_scale(Vector3.ONE * model_scale), Vector3(0.0, 0.0, STONE_OFFSET * model_scale))
	body.add_child(stone)
	if _beds[index] >= 0:
		var bed := bed_scenes[_beds[index]].instantiate() as Node3D
		bed.name = "Bed"
		bed.scale = Vector3.ONE * model_scale
		# Not part of the body: players walk over it.
		grave.add_child(bed)
	_fit_collision(body.get_node("CollisionShape3D") as CollisionShape3D, stone)
	return grave

# Sizes the box to the stone. Every grave gets its own shape.
func _fit_collision(shape_node: CollisionShape3D, stone: Node3D) -> void:
	var bounds := _get_bounds(stone, Transform3D.IDENTITY)
	if bounds.size == Vector3.ZERO:
		return
	var box := BoxShape3D.new()
	box.size = bounds.size
	shape_node.shape = box
	shape_node.position = bounds.get_center()

# Box around every mesh under node, in the space of node's parent. Works before
# the node is in the tree.
func _get_bounds(node: Node3D, parent_transform: Transform3D) -> AABB:
	var own := parent_transform * node.transform
	var bounds := AABB()
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		bounds = own * (node as MeshInstance3D).get_aabb()
	for child: Node in node.get_children():
		if child is Node3D:
			var child_bounds := _get_bounds(child as Node3D, own)
			if child_bounds.size == Vector3.ZERO:
				continue
			bounds = child_bounds if bounds.size == Vector3.ZERO else bounds.merge(child_bounds)
	return bounds

# Places every grave once. Each graveyard and each lone grave has its own random
# numbers, so one grave that ends up different on another computer can't shift
# the others.
func _generate() -> void:
	if _generated:
		return
	_generated = true
	_transforms.clear()
	_stones.clear()
	_beds.clear()
	_ids_by_cell.clear()
	if !terrain or !terrain.shape or !rock_field or !loot_field or stone_scenes.is_empty():
		return
	var sites: Array[Vector2] = []
	for island: Vector3 in terrain.get_isolated_islands():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(sites.size(), grave_seed, 8))
		sites.append(_place_on_island(island, rng))
	for yard: int in graveyard_count:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(yard, grave_seed, 3))
		var center := _find_site(rng, sites, SITE_ATTEMPTS)
		if center.is_finite():
			sites.append(center)
			_place_graveyard(center, graves_per_graveyard, rng)
	for lone: int in lone_graves:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(lone, grave_seed, 4))
		var at := _find_site(rng, sites, LONE_ATTEMPTS)
		if at.is_finite() and _is_free(at):
			sites.append(at)
			_add_grave(at, rng.randf() * TAU, rng)

func _find_site(rng: RandomNumberGenerator, sites: Array[Vector2], attempts: int) -> Vector2:
	var half := Terrain.MAP_SIZE / 2.0
	for attempt: int in attempts:
		var at := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		if !_is_ground_ok(at, min_flatness) or !_is_far_from(at, sites, site_spacing):
			continue
		if keep_clear:
			var clear_at := terrain.to_local(keep_clear.global_position)
			if at.distance_to(Vector2(clear_at.x, clear_at.z)) < keep_clear_radius:
				continue
		return at
	return Vector2.INF

# Tries spots until at least the first grave fits. Returns where the graveyard is, the
# middle of the island if it has none.
func _place_on_island(island: Vector3, rng: RandomNumberGenerator) -> Vector2:
	var middle := Vector2(island.x, island.y)
	for attempt: int in ISLAND_ATTEMPTS:
		var at := middle + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * island.z
		if !_is_ground_ok(at, min_flatness):
			continue
		var before := _transforms.size()
		_place_graveyard(at, graves_per_island, rng)
		if _transforms.size() - before >= mini(graves_per_island.x, 2):
			return at
	return middle

# Rows of graves that all face the same way, with a little disorder. Graves that
# don't fit leave a gap.
func _place_graveyard(center: Vector2, amount: Vector2i, rng: RandomNumberGenerator) -> void:
	var count := rng.randi_range(amount.x, amount.y)
	var per_row := mini(row_length, count)
	var rows := ceili(count / float(per_row))
	var yaw := rng.randf() * TAU
	for i: int in count:
		var column := i % per_row
		@warning_ignore("integer_division")
		var row := i / per_row
		var offset := Vector2((column - (per_row - 1) * 0.5) * spacing.x, (row - (rows - 1) * 0.5) * spacing.y)
		offset += Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
		var at := center + offset.rotated(-yaw)
		var grave_yaw := yaw + deg_to_rad(rng.randf_range(-6.0, 6.0))
		if _is_ground_ok(at, min_flatness) and _is_free(at):
			_add_grave(at, grave_yaw, rng)

func _is_free(at: Vector2) -> bool:
	for other: Transform3D in _transforms:
		if at.distance_to(Vector2(other.origin.x, other.origin.z)) < GRAVE_RADIUS * 1.2:
			return false
	return rock_field.is_clear(at, GRAVE_RADIUS) and loot_field.is_clear(at, GRAVE_RADIUS)

func _is_ground_ok(at: Vector2, flatness: float) -> bool:
	var height := terrain.get_height(at.x, at.y)
	if height < terrain.get_land_floor() + beach_clearance:
		return false
	return _get_slope(at).y >= flatness

# Up direction of the ground a grave would lie on.
func _get_slope(at: Vector2) -> Vector3:
	var s := SLOPE_SAMPLE
	return Vector3(
		terrain.get_height(at.x - s, at.y) - terrain.get_height(at.x + s, at.y),
		2.0 * s,
		terrain.get_height(at.x, at.y - s) - terrain.get_height(at.x, at.y + s),
	).normalized()

func _is_far_from(at: Vector2, others: Array[Vector2], distance: float) -> bool:
	for other: Vector2 in others:
		if at.distance_squared_to(other) < distance * distance:
			return false
	return true

func _add_grave(at: Vector2, yaw: float, rng: RandomNumberGenerator) -> void:
	# Lies on the slope and a little in the ground, so no edge floats.
	var up := _get_slope(at)
	var origin := Vector3(at.x, terrain.get_height(at.x, at.y), at.y) - up * 0.05
	_transforms.append(Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw), origin))
	_stones.append(rng.randi() % stone_scenes.size())
	var has_bed := !bed_scenes.is_empty() and rng.randf() < bed_share
	_beds.append(rng.randi() % bed_scenes.size() if has_bed else -1)
	var cell := _get_cell(origin)
	if !_ids_by_cell.has(cell):
		_ids_by_cell[cell] = []
	_ids_by_cell[cell].append(_transforms.size() - 1)
