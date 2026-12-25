@tool
class_name ForageFieldComponent extends Node
## Places the wild plants that can be picked, and builds the ones near the camera.
## Also knows where bushes slow walkers down, and keeps the grass off small plants.
## Editor and every peer; generated from
## the world seed, so nothing is synced.

## A plant was added to the world. Emitted again whenever its chunk is rebuilt.
signal plant_built(id: int, forageable: ForageableComponent)

const GROUP: StringName = &"forage_field"
const CHUNK_ROOT: String = "ForageChunks"
const CHUNK_SIZE: float = 32.0
const UPDATE_INTERVAL: float = 0.15
const CHUNKS_PER_UPDATE: int = 2
## Ids of the second kind start here, of the third at twice this, and so on. So
## the count of one kind doesn't change the ids of the others.
const IDS_PER_KIND: int = 1000
## Tries per patch. Only a small part of the map is beach.
const PATCH_ATTEMPTS: int = 2000
const PLANT_ATTEMPTS: int = 20
## Tree share above and below which the ground counts as forest and as meadow.
const FOREST_SHARE: float = 0.7
const MEADOW_SHARE: float = 0.5
## Size of the squares for finding the plants around a position.
const SQUARE_SIZE: float = 4.0

@export var terrain: Terrain
## Plants stay clear of these rocks and of tree trunks.
@export var rock_field: RockFieldComponent
## Plants stay clear of these containers.
@export var loot_field: LootFieldComponent
## Every kind says how many of it there are. The order decides their ids.
@export var plants: Array[ForageData] = []
@export var forage_seed: int = 0:
	set(value):
		forage_seed = value
		rebuild()
@export_range(40.0, 500.0, 10.0, "suffix:m") var view_distance: float = 140.0

@export_group("Placement")
## Plants need ground at least this flat. 1 is perfectly flat.
@export_range(0.0, 1.0, 0.01) var min_flatness: float = 0.88:
	set(value):
		min_flatness = value
		rebuild()
## Least height of the beach plants above the water.
@export_range(0.0, 2.0, 0.05, "suffix:m") var water_clearance: float = 0.6:
	set(value):
		water_clearance = value
		rebuild()
## Nothing near this node (the player spawn).
@export var keep_clear: Node3D
@export_range(0.0, 50.0, 1.0, "suffix:m") var keep_clear_radius: float = 5.0

# Everything below is relative to the terrain and filled by _generate().
var _generated: bool = false
var _transforms: Dictionary[int, Transform3D] = {}
var _scenes: Dictionary[int, PackedScene] = {}
var _ids_by_cell: Dictionary[Vector2i, Array] = {}
# Plants whose slow or grass-free circle touches a square of SQUARE_SIZE.
var _ids_by_square: Dictionary[Vector2i, PackedInt32Array] = {}
var _update_timer: float = 0.0

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if !terrain or !rock_field or !loot_field or plants.is_empty():
		push_error("forage field component is missing a reference")
		set_process(false)
		return
	terrain.shape_changed.connect(rebuild)
	terrain.grass_filter = has_grass_at
	terrain.clear_grass()

func _process(delta: float) -> void:
	_update_timer += delta
	if _update_timer < UPDATE_INTERVAL or !terrain.shape:
		return
	_update_timer = 0.0
	terrain.stream_chunks(CHUNK_ROOT, CHUNK_SIZE, view_distance, CHUNKS_PER_UPDATE, _build_chunk)

static func find_in(node: Node) -> ForageFieldComponent:
	return ComponentFinder.find(node, ForageFieldComponent) as ForageFieldComponent

## The plants of the loaded level, or null in a level without any. For things that
## are not part of the level (players, zombies).
static func find_for(node: Node) -> ForageFieldComponent:
	if node == null or !node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(GROUP) as ForageFieldComponent

## Drops all plants, so they are placed again with the current settings.
func rebuild() -> void:
	_generated = false
	if is_node_ready() and terrain:
		terrain.clear_chunks(CHUNK_ROOT)
		terrain.clear_grass()

## Works for every plant on the map, also where no chunk is built.
func has_plant(id: int) -> bool:
	_generate()
	return _transforms.has(id)

func get_plant_ids() -> Array[int]:
	_generate()
	return _transforms.keys()

## Global transform of a plant, also where no chunk is built.
func get_plant_transform(id: int) -> Transform3D:
	_generate()
	return terrain.global_transform * _transforms[id]

func get_data(id: int) -> ForageData:
	@warning_ignore("integer_division")
	return plants[id / IDS_PER_KIND]

## The plant, or null if its chunk is not built here.
func get_forageable(id: int) -> ForageableComponent:
	if !has_plant(id):
		return null
	var cell := _get_cell(_transforms[id].origin, CHUNK_SIZE)
	return ForageableComponent.find_in(
		terrain.get_node_or_null("%s/chunk_%d_%d/plant_%d" % [CHUNK_ROOT, cell.x, cell.y, id]))

## Part of the normal speed that is left for someone with its feet at a global
## position: 1 outside of the bushes. Picked bushes still slow.
func get_speed_factor(at: Vector3) -> float:
	_generate()
	var local := terrain.to_local(at)
	var factor := 1.0
	for id: int in _get_ids_near(local):
		var plant := _transforms[id]
		var data := get_data(id)
		var reach := data.slow_radius * plant.basis.get_scale().x
		var away := local - plant.origin
		# A jump over it doesn't touch it.
		if Vector2(away.x, away.z).length() < reach and away.y < reach:
			factor = minf(factor, data.slow_factor)
	return factor

## False right next to small plants, so the grass doesn't hide them. The position is
## relative to the terrain.
func has_grass_at(at: Vector2) -> bool:
	_generate()
	for id: int in _get_ids_near(Vector3(at.x, 0.0, at.y)):
		var plant := _transforms[id]
		if at.distance_to(Vector2(plant.origin.x, plant.origin.z)) < get_data(id).grass_gap * plant.basis.get_scale().x:
			return false
	return true

func _get_ids_near(at: Vector3) -> PackedInt32Array:
	return _ids_by_square.get(_get_cell(at, SQUARE_SIZE), PackedInt32Array())

func _get_cell(at: Vector3, cell_size: float) -> Vector2i:
	var half := Terrain.MAP_SIZE / 2.0
	return Vector2i(floori((at.x + half) / cell_size), floori((at.z + half) / cell_size))

func _build_chunk(root: Node3D, cell: Vector2i) -> void:
	_generate()
	var center := terrain.chunk_center(cell, CHUNK_SIZE)
	# Even an empty chunk gets a node, so it isn't rebuilt every update.
	var chunk := Node3D.new()
	chunk.name = "chunk_%d_%d" % [cell.x, cell.y]
	chunk.position = Vector3(center.x, 0.0, center.y)
	root.add_child(chunk)
	for id: int in _ids_by_cell.get(cell, []):
		var plant := _scenes[id].instantiate() as Node3D
		plant.name = "plant_%d" % id
		plant.transform = _transforms[id].translated(-chunk.position)
		chunk.add_child(plant)
		# Component scripts don't run in the editor.
		if Engine.is_editor_hint():
			continue
		var forageable := ForageableComponent.find_in(plant)
		if forageable:
			forageable.id = id
			forageable.data = get_data(id)
			plant_built.emit(id, forageable)

# Places every plant once. Each patch has its own random numbers, so one plant
# that ends up different on another computer can't shift the others.
func _generate() -> void:
	if _generated:
		return
	_generated = true
	_transforms.clear()
	_scenes.clear()
	_ids_by_cell.clear()
	_ids_by_square.clear()
	if !terrain or !terrain.shape or !rock_field or !loot_field:
		return
	for kind: int in plants.size():
		if plants[kind] and !plants[kind].scenes.is_empty():
			_place_kind(kind, plants[kind])

func _place_kind(kind: int, data: ForageData) -> void:
	var centers: Array[Vector2] = []
	var islands := terrain.get_isolated_islands()
	var next := 0
	var patch := 0
	while next < mini(data.count, IDS_PER_KIND):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector4i(patch, kind, forage_seed, 4))
		# The first patches grow on the isolated islands.
		var island := islands[patch % islands.size()] if patch < islands.size() * data.patches_per_island else Vector3.ZERO
		patch += 1
		var size := maxi(rng.randi_range(data.patch_size.x, data.patch_size.y), 1)
		size = mini(size, data.count - next)
		var center := _find_patch_center(rng, centers, data, island)
		if !center.is_finite():
			center = _find_patch_center(rng, centers, data, Vector3.ZERO)
		if center.is_finite():
			centers.append(center)
			for i: int in size:
				_place_plant(kind * IDS_PER_KIND + next + i, center, data, rng)
		next += size

# On one island (middle and reach), or anywhere if its reach is 0.
func _find_patch_center(rng: RandomNumberGenerator, centers: Array[Vector2], data: ForageData, island: Vector3) -> Vector2:
	var half := Terrain.MAP_SIZE / 2.0
	for attempt: int in PATCH_ATTEMPTS:
		var at := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		if island.z > 0.0:
			at = Vector2(island.x, island.y) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * island.z
		if _is_ground_ok(at, data.habitat) and _is_far_from(at, centers, data.patch_spacing):
			return at
	return Vector2.INF

func _place_plant(id: int, center: Vector2, data: ForageData, rng: RandomNumberGenerator) -> void:
	for attempt: int in PLANT_ATTEMPTS:
		var reach := data.patch_radius if data.patch_size.y > 1 else minf(attempt * 0.5, 5.0)
		var at := center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * reach
		var size := rng.randf_range(data.scale_range.x, data.scale_range.y)
		var yaw := rng.randf() * TAU
		var scene := data.scenes[rng.randi() % data.scenes.size()]
		if _is_ground_ok(at, data.habitat) and _is_free(at, data.radius * size):
			_add_plant(id, at, size, yaw, scene, data)
			return

func _is_ground_ok(at: Vector2, habitat: ForageData.Habitat) -> bool:
	var height := terrain.get_height(at.x, at.y)
	if habitat == ForageData.Habitat.BEACH:
		if height < terrain.sea_level + water_clearance or height >= terrain.get_land_floor():
			return false
		return terrain.get_normal(at.x, at.y).y >= min_flatness
	if height < terrain.get_land_floor() or height > terrain.tree_max_height:
		return false
	if habitat == ForageData.Habitat.FOREST and terrain.get_tree_share(at.x, at.y) < FOREST_SHARE:
		return false
	if habitat == ForageData.Habitat.MEADOW and terrain.get_tree_share(at.x, at.y) > MEADOW_SHARE:
		return false
	return terrain.get_normal(at.x, at.y).y >= min_flatness

func _is_far_from(at: Vector2, others: Array[Vector2], distance: float) -> bool:
	for other: Vector2 in others:
		if at.distance_squared_to(other) < distance * distance:
			return false
	return true

func _is_free(at: Vector2, radius: float) -> bool:
	if keep_clear:
		var clear_at := terrain.to_local(keep_clear.global_position)
		if at.distance_to(Vector2(clear_at.x, clear_at.z)) < keep_clear_radius + radius:
			return false
	return _is_clear_of_plants(at, radius) and loot_field.is_clear(at, radius) and rock_field.is_clear(at, radius)

func _is_clear_of_plants(at: Vector2, radius: float) -> bool:
	var cell := _get_cell(Vector3(at.x, 0.0, at.y), CHUNK_SIZE)
	for y: int in range(cell.y - 1, cell.y + 2):
		for x: int in range(cell.x - 1, cell.x + 2):
			for id: int in _ids_by_cell.get(Vector2i(x, y), []):
				var other := _transforms[id]
				var distance := radius + get_data(id).radius * other.basis.get_scale().x
				if at.distance_to(Vector2(other.origin.x, other.origin.z)) < distance:
					return false
	return true

func _add_plant(id: int, at: Vector2, size: float, yaw: float, scene: PackedScene, data: ForageData) -> void:
	# Upright like the trees, and a little in the ground, so no edge floats.
	var origin := Vector3(at.x, terrain.get_height(at.x, at.y) - 0.05 * size, at.y)
	_transforms[id] = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), origin)
	_scenes[id] = scene
	var cell := _get_cell(origin, CHUNK_SIZE)
	if !_ids_by_cell.has(cell):
		_ids_by_cell[cell] = []
	_ids_by_cell[cell].append(id)
	var circle := maxf(data.slow_radius, data.grass_gap)
	if circle <= 0.0:
		return
	var reach := Vector3.ONE * circle * size
	var from := _get_cell(origin - reach, SQUARE_SIZE)
	var to := _get_cell(origin + reach, SQUARE_SIZE)
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var ids: PackedInt32Array = _ids_by_square.get(Vector2i(x, y), PackedInt32Array())
			ids.append(id)
			_ids_by_square[Vector2i(x, y)] = ids
