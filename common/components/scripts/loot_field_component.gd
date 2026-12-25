@tool
class_name LootFieldComponent extends Node
## Places loot containers in small camps and on the beach, and the rare chests on the
## isolated islands. Builds the ones near the camera. Editor and every peer; generated from the world seed, so
## nothing is synced.

## A container was added to the world. Emitted again whenever its chunk is rebuilt.
signal container_built(id: int, lootable: LootableComponent)

const CHUNK_ROOT: String = "LootChunks"
const CHUNK_SIZE: float = 32.0
const UPDATE_INTERVAL: float = 0.15
const CHUNKS_PER_UPDATE: int = 2
## Tries per group. Only a small part of the map is beach.
const GROUP_ATTEMPTS: int = 3000
const CONTAINER_ATTEMPTS: int = 60
const CHEST_ATTEMPTS: int = 600
## Chest ids start here, so the other counts don't change them.
const CHEST_ID_START: int = 1000
## Distance between the points that decide how a container lies, from its middle.
const SLOPE_SAMPLE: float = 0.6

@export var terrain: Terrain
## Containers stay clear of these rocks and of tree trunks.
@export var rock_field: RockFieldComponent
## Every kind says how many of it there are.
@export var containers: Array[LootData] = []
@export var loot_seed: int = 0:
	set(value):
		loot_seed = value
		rebuild()
@export_range(40.0, 500.0, 10.0, "suffix:m") var view_distance: float = 130.0

@export_group("Camps")
@export var per_camp: Vector2i = Vector2i(3, 5):
	set(value):
		per_camp = value
		rebuild()
@export_range(1.0, 10.0, 0.5, "suffix:m") var camp_radius: float = 3.0:
	set(value):
		camp_radius = value
		rebuild()

@export_group("Beach")
## Part of the groups that is washed up on the beach instead of in a camp.
@export_range(0.0, 1.0, 0.05) var beach_share: float = 0.6:
	set(value):
		beach_share = value
		rebuild()
@export var per_beach_spot: Vector2i = Vector2i(1, 2):
	set(value):
		per_beach_spot = value
		rebuild()
## Least height above the water.
@export_range(0.0, 2.0, 0.05, "suffix:m") var water_clearance: float = 0.7:
	set(value):
		water_clearance = value
		rebuild()

@export_group("Isolated islands")
## The rare chest. Its count is not used.
@export var chest: LootData:
	set(value):
		chest = value
		rebuild()
## Islands that reach at least this far from their middle get two chests, the others
## one.
@export_range(10.0, 200.0, 1.0, "suffix:m") var two_chests_reach: float = 55.0:
	set(value):
		two_chests_reach = value
		rebuild()
## Least distance between two chests.
@export_range(0.0, 100.0, 1.0, "suffix:m") var chest_spacing: float = 25.0:
	set(value):
		chest_spacing = value
		rebuild()
## Groups of the other containers on each of these islands. They are part of the
## counts, so there are fewer on the main island.
@export_range(0, 10) var groups_per_island: int = 1:
	set(value):
		groups_per_island = value
		rebuild()

@export_group("Placement")
## Containers need ground at least this flat. 1 is perfectly flat.
@export_range(0.0, 1.0, 0.01) var min_flatness: float = 0.94:
	set(value):
		min_flatness = value
		rebuild()
## Least distance between two groups.
@export_range(0.0, 100.0, 1.0, "suffix:m") var group_spacing: float = 25.0:
	set(value):
		group_spacing = value
		rebuild()
## Nothing near this node (the player spawn).
@export var keep_clear: Node3D
@export_range(0.0, 50.0, 1.0, "suffix:m") var keep_clear_radius: float = 12.0

# Everything below is relative to the terrain and filled by _generate().
var _generated: bool = false
var _transforms: Dictionary[int, Transform3D] = {}
var _kinds: Dictionary[int, LootData] = {}
var _scenes: Dictionary[int, PackedScene] = {}
var _ids_by_cell: Dictionary[Vector2i, Array] = {}
var _chest_ids: Array[int] = []
var _update_timer: float = 0.0

func _ready() -> void:
	if !terrain or !rock_field or containers.is_empty():
		push_error("loot field component is missing a reference")
		set_process(false)
		return
	terrain.shape_changed.connect(rebuild)

func _process(delta: float) -> void:
	_update_timer += delta
	if _update_timer < UPDATE_INTERVAL or !terrain.shape:
		return
	_update_timer = 0.0
	terrain.stream_chunks(CHUNK_ROOT, CHUNK_SIZE, view_distance, CHUNKS_PER_UPDATE, _build_chunk)

static func find_in(node: Node) -> LootFieldComponent:
	return ComponentFinder.find(node, LootFieldComponent) as LootFieldComponent

## Drops all containers, so they are placed again with the current settings.
func rebuild() -> void:
	_generated = false
	if is_node_ready() and terrain:
		terrain.clear_chunks(CHUNK_ROOT)

## Works for every container on the map, also where no chunk is built.
func has_container(id: int) -> bool:
	_generate()
	return _transforms.has(id)

## Global transform of a container, also where no chunk is built.
func get_container_transform(id: int) -> Transform3D:
	_generate()
	return terrain.global_transform * _transforms[id]

func get_data(id: int) -> LootData:
	_generate()
	return _kinds[id]

## Every rare chest. The ids go on without a gap for a chest that had no room.
func get_chest_ids() -> Array[int]:
	_generate()
	return _chest_ids

## True if a circle (relative to the terrain) touches no container. For other
## things that are placed on the island.
func is_clear(at: Vector2, radius: float) -> bool:
	_generate()
	for id: int in _transforms:
		var origin := _transforms[id].origin
		if at.distance_to(Vector2(origin.x, origin.z)) < radius + _kinds[id].radius:
			return false
	return true

## The container, or null if its chunk is not built here.
func get_lootable(id: int) -> LootableComponent:
	if !has_container(id):
		return null
	var cell := _get_cell(_transforms[id].origin)
	return LootableComponent.find_in(
		terrain.get_node_or_null("%s/chunk_%d_%d/container_%d" % [CHUNK_ROOT, cell.x, cell.y, id]))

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
	for id: int in _ids_by_cell.get(cell, []):
		var container := _scenes[id].instantiate() as Node3D
		container.name = "container_%d" % id
		container.transform = _transforms[id].translated(-chunk.position)
		chunk.add_child(container)
		# Component scripts don't run in the editor.
		if Engine.is_editor_hint():
			continue
		var lootable := LootableComponent.find_in(container)
		if lootable:
			lootable.id = id
			lootable.data = _kinds[id]
			container_built.emit(id, lootable)

# Places every container once. Which id is which kind and in which group only
# depends on the seed and the counts, and each group has its own random numbers.
# So one container that ends up different on another computer can't shift others.
func _generate() -> void:
	if _generated:
		return
	_generated = true
	_transforms.clear()
	_kinds.clear()
	_scenes.clear()
	_ids_by_cell.clear()
	_chest_ids.clear()
	if !terrain or !terrain.shape or !rock_field:
		return
	_place_chests()
	var islands := terrain.get_isolated_islands()
	var order := _get_shuffled_kinds()
	var centers: Array[Vector2] = []
	var next_id := 0
	var group := 0
	while next_id < order.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(group, loot_seed, 1))
		# The first groups go to the isolated islands.
		var island := islands[group % islands.size()] if group < islands.size() * groups_per_island else Vector3.ZERO
		group += 1
		var on_beach := rng.randf() < beach_share
		var limits := per_beach_spot if on_beach else per_camp
		var size := maxi(rng.randi_range(limits.x, limits.y), 1)
		size = mini(size, order.size() - next_id)
		var center := _find_group_center(rng, centers, on_beach, island)
		if !center.is_finite():
			center = _find_group_center(rng, centers, on_beach, Vector3.ZERO)
		if center.is_finite():
			centers.append(center)
			_place_group(next_id, order.slice(next_id, next_id + size), center, on_beach, rng)
		next_id += size

func _get_shuffled_kinds() -> Array[LootData]:
	var order: Array[LootData] = []
	for kind: LootData in containers:
		if !kind or kind.scenes.is_empty():
			continue
		for i: int in kind.count:
			order.append(kind)
	# Array.shuffle() can't be seeded.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(loot_seed, 0, 2))
	for i: int in range(order.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var kind := order[i]
		order[i] = order[other]
		order[other] = kind
	return order

# Each chest has its own random numbers.
func _place_chests() -> void:
	if !chest or chest.scenes.is_empty():
		return
	var id := CHEST_ID_START
	for island: Vector3 in terrain.get_isolated_islands():
		var spots: Array[Vector2] = []
		for i: int in 2 if island.z >= two_chests_reach else 1:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(Vector3i(id, loot_seed, 7))
			var at := _find_chest_spot(rng, island, spots)
			if at.is_finite():
				spots.append(at)
				_chest_ids.append(id)
				_add_container(id, at, rng.randf() * TAU, chest, chest.scenes[rng.randi() % chest.scenes.size()])
			id += 1

# Anywhere on the island above the beach. The flattest place found if none is flat
# enough. INF if there is no room.
func _find_chest_spot(rng: RandomNumberGenerator, island: Vector3, others: Array[Vector2]) -> Vector2:
	var nobody: Array[Vector3] = []
	var spot := Vector2.INF
	var spot_flatness := 0.0
	for attempt: int in CHEST_ATTEMPTS:
		var at := _pick_in(rng, island)
		var flatness := _get_slope(at).y
		if flatness <= spot_flatness or terrain.get_height(at.x, at.y) < terrain.get_land_floor():
			continue
		if !_is_far_from(at, others, chest_spacing) or !_is_free(at, chest.radius, nobody):
			continue
		spot = at
		spot_flatness = flatness
		if flatness >= min_flatness:
			break
	return spot

# A random position on an island: middle (x and y) and reach (z).
func _pick_in(rng: RandomNumberGenerator, island: Vector3) -> Vector2:
	return Vector2(island.x, island.y) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * island.z

# On one island, or anywhere if its reach is 0.
func _find_group_center(rng: RandomNumberGenerator, centers: Array[Vector2], on_beach: bool, island: Vector3) -> Vector2:
	var half := Terrain.MAP_SIZE / 2.0
	for attempt: int in GROUP_ATTEMPTS:
		var at := _pick_in(rng, island) if island.z > 0.0 \
			else Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		if _is_ground_ok(at, on_beach) and _is_far_from(at, centers, group_spacing):
			return at
	return Vector2.INF

func _is_ground_ok(at: Vector2, on_beach: bool) -> bool:
	var height := terrain.get_height(at.x, at.y)
	var is_beach := height < terrain.get_land_floor()
	if is_beach != on_beach or height < terrain.sea_level + water_clearance:
		return false
	return _get_slope(at).y >= min_flatness

# Up direction of the ground a container would stand on.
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

func _place_group(first_id: int, kinds: Array[LootData], center: Vector2, on_beach: bool, rng: RandomNumberGenerator) -> void:
	# x and y are the place, z is the radius.
	var placed: Array[Vector3] = []
	for i: int in kinds.size():
		var kind := kinds[i]
		for attempt: int in CONTAINER_ATTEMPTS:
			# Looks further away from the center when there is little space.
			var reach := camp_radius * (1.0 + attempt / float(CONTAINER_ATTEMPTS))
			var at := center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * reach
			var yaw := rng.randf() * TAU
			var scene := kind.scenes[rng.randi() % kind.scenes.size()]
			if !_is_ground_ok(at, on_beach) or !_is_free(at, kind.radius, placed):
				continue
			placed.append(Vector3(at.x, at.y, kind.radius))
			_add_container(first_id + i, at, yaw, kind, scene)
			break

func _is_free(at: Vector2, radius: float, placed: Array[Vector3]) -> bool:
	for other: Vector3 in placed:
		if at.distance_to(Vector2(other.x, other.y)) < radius + other.z:
			return false
	for id: int in _chest_ids:
		var origin := _transforms[id].origin
		if at.distance_to(Vector2(origin.x, origin.z)) < radius + chest.radius:
			return false
	if keep_clear:
		var clear_at := terrain.to_local(keep_clear.global_position)
		if at.distance_to(Vector2(clear_at.x, clear_at.z)) < keep_clear_radius + radius:
			return false
	return rock_field.is_clear(at, radius)

func _add_container(id: int, at: Vector2, yaw: float, kind: LootData, scene: PackedScene) -> void:
	# Lies flat on the slope and a little in the ground, so no edge floats.
	var up := _get_slope(at)
	var origin := Vector3(at.x, terrain.get_height(at.x, at.y), at.y) - up * 0.05
	_transforms[id] = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw), origin)
	_kinds[id] = kind
	_scenes[id] = scene
	var cell := _get_cell(origin)
	if !_ids_by_cell.has(cell):
		_ids_by_cell[cell] = []
	_ids_by_cell[cell].append(id)
