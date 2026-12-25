@tool
class_name IslandShape extends Resource
## Describes one island: its coast, hills, mountains, lakes and forests. Every
## number comes from island_seed, so every peer gets the same island. Pure data and
## math, it builds nothing; Terrain does.
##
## Heights are metres above the sea, positions are metres from the middle.

# Keep the random numbers of the parts apart from each other.
const _SALT_COAST: int = 11
const _SALT_MOUNTAIN: int = 12
const _SALT_RIDGE: int = 13
const _SALT_LAKE: int = 14
const _SALT_FOREST: int = 15
const _PLACE_ATTEMPTS: int = 200
# Where the land starts to slope down to the sea floor and where it gets there, as
# parts of the radius. The shore ends up at about 1.
const _SLOPE_START: float = 0.85
const _SLOPE_END: float = 1.35
# The shore is looked for from this far out in steps of this size, both as parts of
# the radius.
const _SHORE_SEARCH: float = 1.6
const _SHORE_STEP: float = 0.01

@export var island_seed: int = 0:
	set(value):
		island_seed = value
		_change()
## Distance from the middle to the shore, before the coast gets its bays.
@export_range(20.0, 550.0, 5.0, "suffix:m") var radius: float = 400.0:
	set(value):
		radius = value
		_change()
@export_range(1.0, 100.0, 1.0, "suffix:m") var seabed_depth: float = 20.0:
	set(value):
		seabed_depth = value
		_change()

@export_group("Shore")
## Width of the shore in metres: on land from the water up to the full height (x),
## and in the sea down to the sea floor (y). 0 makes it a part of the radius, which
## is too steep to climb on a small island.
@export var shore_width: Vector2 = Vector2.ZERO:
	set(value):
		shore_width = value
		_change()

@export_group("Coast")
## How deep the bays cut in and how far the peninsulas reach out.
@export_range(0.0, 1.0, 0.01) var coast_irregularity: float = 0.5:
	set(value):
		coast_irregularity = value
		_change()
## Size of the bays and peninsulas.
@export_range(50.0, 1000.0, 10.0, "suffix:m") var coast_scale: float = 300.0:
	set(value):
		coast_scale = value
		_change()

@export_group("Hills")
@export var hill_noise: FastNoiseLite:
	set(value):
		if hill_noise and hill_noise.changed.is_connected(_change):
			hill_noise.changed.disconnect(_change)
		hill_noise = value
		if hill_noise:
			hill_noise.changed.connect(_change)
		_change()
## Height of the land without hills.
@export_range(0.0, 30.0, 0.5, "suffix:m") var land_height: float = 5.0:
	set(value):
		land_height = value
		_change()
@export_range(0.0, 64.0, 0.5, "suffix:m") var hill_height: float = 7.0:
	set(value):
		hill_height = value
		_change()

@export_group("Mountains")
@export_range(0, 10) var mountain_count: int = 2:
	set(value):
		mountain_count = value
		_change()
## The first mountain gets the largest height, the last one the smallest.
@export var mountain_height: Vector2 = Vector2(42.0, 70.0):
	set(value):
		mountain_height = value
		_change()
@export var mountain_radius: Vector2 = Vector2(100.0, 145.0):
	set(value):
		mountain_radius = value
		_change()
## 0 is a smooth cone, higher values carve ridges and cliffs into it.
@export_range(0.0, 1.0, 0.05) var ridge_strength: float = 0.45:
	set(value):
		ridge_strength = value
		_change()

@export_group("Lakes")
@export_range(0, 20) var lake_count: int = 3:
	set(value):
		lake_count = value
		_change()
@export var lake_radius: Vector2 = Vector2(28.0, 48.0):
	set(value):
		lake_radius = value
		_change()
## Lakes are dug below the sea level, so the sea's surface is their water too.
@export_range(1.0, 20.0, 0.5, "suffix:m") var lake_depth: float = 6.0:
	set(value):
		lake_depth = value
		_change()
## No mountains or lakes this close to the middle, where the players start.
@export_range(0.0, 300.0, 5.0, "suffix:m") var middle_clearance: float = 80.0:
	set(value):
		middle_clearance = value
		_change()

@export_group("Forests")
## Size of the forests and the meadows between them.
@export_range(20.0, 500.0, 5.0, "suffix:m") var forest_scale: float = 220.0:
	set(value):
		forest_scale = value
		_change()
## Higher values give more forest and less meadow.
@export_range(-0.5, 0.5, 0.01) var forest_amount: float = 0.04:
	set(value):
		forest_amount = value
		_change()
## Trees in a meadow, as a part of those in a forest.
@export_range(0.0, 1.0, 0.01) var meadow_trees: float = 0.06:
	set(value):
		meadow_trees = value
		_change()

var _is_prepared: bool = false
var _hills: FastNoiseLite = null
var _coast: FastNoiseLite = null
var _ridges: FastNoiseLite = null
var _forest: FastNoiseLite = null
# x and y are the middle, z is the radius.
var _mountains: Array[Vector3] = []
var _peaks: PackedFloat32Array = PackedFloat32Array()
var _lakes: Array[Vector3] = []

## Metres above the sea, negative under it.
func get_height(x: float, z: float) -> float:
	_prepare()
	var at := Vector2(x, z)
	var shore := _get_shore(at)
	var past_shore := (shore - 1.0) * radius
	if shore_width.y > 0.0 and past_shore >= 0.0:
		return -seabed_depth * smoothstep(0.0, shore_width.y, past_shore)
	if shore_width.y <= 0.0 and shore >= _SLOPE_END:
		return -seabed_depth
	var height := land_height
	if _hills:
		height += _hills.get_noise_2d(x, z) * hill_height
	for i: int in _mountains.size():
		height += _get_mountain(i, at)
	for lake: Vector3 in _lakes:
		var distance := at.distance_to(Vector2(lake.x, lake.y))
		if distance < lake.z * 2.0:
			# The noise bends the shore, so it isn't a circle.
			var part := distance / lake.z + _ridges.get_noise_2d(x, z) * 0.6
			height = lerpf(-lake_depth, height, smoothstep(0.55, 1.5, part))
	if shore_width.y > 0.0:
		return height * smoothstep(0.0, shore_width.x, -past_shore)
	return lerpf(height, -seabed_depth, smoothstep(_SLOPE_START, _SLOPE_END, shore))

## Part of the trees that grow here: 1 in a forest, meadow_trees in a meadow.
func get_tree_share(x: float, z: float) -> float:
	_prepare()
	return lerpf(meadow_trees, 1.0, smoothstep(-0.1, 0.12, _forest.get_noise_2d(x, z) + forest_amount))

## The outermost places in evenly spread directions around the middle where the water
## is no deeper than depth (0 is the shore). Shoals narrower than min_width don't
## count. Directions without any are left out.
func get_shore_points(directions: int, depth: float = 0.0, min_width: float = 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	var step := radius * _SHORE_STEP
	for i: int in directions:
		var direction := Vector2.from_angle(TAU * i / directions)
		var distance := radius * _SHORE_SEARCH
		var edge := 0.0
		while distance > 0.0:
			var is_shallow := get_height(direction.x * distance, direction.y * distance) > -depth
			if !is_shallow:
				edge = 0.0
			elif edge == 0.0:
				edge = distance
			if edge > 0.0 and edge - distance >= min_width:
				break
			distance -= step
		if edge > 0.0:
			points.append(direction * edge)
	return points

## Middle (x and y) and radius (z) of every mountain, the highest first.
func get_mountains() -> Array[Vector3]:
	_prepare()
	return _mountains

## Middle (x and y) and radius (z) of every lake.
func get_lakes() -> Array[Vector3]:
	_prepare()
	return _lakes

func _change() -> void:
	_is_prepared = false
	emit_changed()

func _prepare() -> void:
	if _is_prepared:
		return
	_is_prepared = true
	_hills = null
	if hill_noise:
		# A copy, because the resource file keeps the original.
		_hills = hill_noise.duplicate() as FastNoiseLite
		_hills.seed = island_seed
	_coast = _make_noise(_SALT_COAST, coast_scale, 4)
	_ridges = _make_noise(_SALT_RIDGE, 55.0, 3)
	_forest = _make_noise(_SALT_FOREST, forest_scale, 2)
	_place_mountains()
	_place_lakes()

func _make_noise(salt: int, size: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	# FastNoiseLite takes 32 bits.
	noise.seed = hash(Vector2i(island_seed, salt)) & 0x7FFFFFFF
	noise.frequency = 1.0 / size
	noise.fractal_octaves = octaves
	return noise

# How far out a position is: 0 in the middle, about 1 at the shore.
func _get_shore(at: Vector2) -> float:
	return at.length() / radius - _coast.get_noise_2d(at.x, at.y) * coast_irregularity

func _get_mountain(index: int, at: Vector2) -> float:
	var mountain := _mountains[index]
	var part := at.distance_to(Vector2(mountain.x, mountain.y)) / mountain.z
	if part >= 1.0:
		return 0.0
	# Between 0 in a gully and 1 on a ridge.
	var ridge := 1.0 - minf(absf(_ridges.get_noise_2d(at.x, at.y)) * 2.5, 1.0)
	return _peaks[index] * pow(1.0 - part, 1.5) * lerpf(1.0, ridge, ridge_strength)

func _place_mountains() -> void:
	_mountains.clear()
	_peaks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(island_seed, _SALT_MOUNTAIN))
	for i: int in mountain_count:
		var rank := 1.0 - i / maxf(mountain_count - 1.0, 1.0)
		var size := lerpf(mountain_radius.x, mountain_radius.y, rank)
		var at := _find_place(rng, size, 0.5, _mountains)
		if at.is_finite():
			_mountains.append(Vector3(at.x, at.y, size))
			_peaks.append(lerpf(mountain_height.x, mountain_height.y, rank))

func _place_lakes() -> void:
	_lakes.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(island_seed, _SALT_LAKE))
	for i: int in lake_count:
		var size := rng.randf_range(lake_radius.x, lake_radius.y)
		var at := _find_place(rng, size * 1.5, 1.0, _mountains + _lakes)
		if at.is_finite():
			_lakes.append(Vector3(at.x, at.y, size))

# A spot on land, clear of the middle and of the other circles. dry is the part of
# the radius that has to be away from the shore. INF if there is none.
func _find_place(rng: RandomNumberGenerator, size: float, dry: float, others: Array[Vector3]) -> Vector2:
	for attempt: int in _PLACE_ATTEMPTS:
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * radius
		if at.length() < middle_clearance + size * 0.8:
			continue
		if _is_dry(at, size * dry) and _is_clear(at, size, others):
			return at
	return Vector2.INF

func _is_dry(at: Vector2, distance: float) -> bool:
	for i: int in 8:
		if _get_shore(at + Vector2.from_angle(TAU * i / 8.0) * distance) > _SLOPE_START:
			return false
	return true

func _is_clear(at: Vector2, size: float, others: Array[Vector3]) -> bool:
	for other: Vector3 in others:
		if at.distance_to(Vector2(other.x, other.y)) < size + other.z * 0.9:
			return false
	return true
