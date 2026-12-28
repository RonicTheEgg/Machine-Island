@tool
class_name IsolatedIslands extends Resource
## The small islands in the sea around the main island: how many, how big and how
## far a swim. Every number comes from island_seed, so every peer gets the same
## ones. Pure data and math, it builds nothing; Terrain does.
##
## Heights are metres above the sea, positions are metres from the middle of the
## main island.

# Keep the random numbers of the parts apart from each other.
const _SALT_COUNT: int = 21
const _SALT_ISLAND: int = 22
const _PLACE_ATTEMPTS: int = 60
# Directions the shore is looked for in, around the main island and a small one.
const _MAIN_SHORE_POINTS: int = 240
const _SHORE_POINTS: int = 24
# Up to this depth players walk, deeper they swim (SwimComponent.float_depth).
const _WADE_DEPTH: float = 2.0
# The swim is measured from shallows at least this wide. Narrower ones could be cut
# off from the main island by more water.
const _MIN_WIDTH: float = 90.0
# Least part of the shortest swim to the narrow ones, so nobody can walk over.
const _MIN_SWIM: float = 0.85
# Deep water around the circle of an island, in metres.
const _MARGIN: float = 5.0

@export var island_seed: int = 0:
	set(value):
		island_seed = value
		emit_changed()
## What every island looks like. Its seed and radius are replaced.
@export var template: IslandShape:
	set(value):
		if template and template.changed.is_connected(emit_changed):
			template.changed.disconnect(emit_changed)
		template = value
		if template:
			template.changed.connect(emit_changed)
		emit_changed()
## Fewest and most islands.
@export var count: Vector2i = Vector2i(3, 6):
	set(value):
		count = value
		emit_changed()
## Smallest and largest radius, before the coast gets its bays.
@export var radius: Vector2 = Vector2(25.0, 55.0):
	set(value):
		radius = value
		emit_changed()
## Shortest and longest swim from the main island, between the places where the feet
## touch the ground. A full stamina bar lasts about 90 m of calm swimming and about
## 115 m of sprinting, so the far ones are barely reachable without sprinting.
@export var gap: Vector2 = Vector2(80.0, 95.0):
	set(value):
		gap = value
		emit_changed()
## Least water between two of these islands.
@export_range(0.0, 300.0, 5.0, "suffix:m") var spacing: float = 60.0:
	set(value):
		spacing = value
		emit_changed()
## No land farther than this from the middle, so it stays clear of the current
## (WaterComponent) and the edge of the map.
@export_range(100.0, 2000.0, 10.0, "suffix:m") var farthest: float = 700.0:
	set(value):
		farthest = value
		emit_changed()

# x and y are the middle, z is how far its land reaches. The largest one first.
var _islands: Array[Vector3] = []
var _shapes: Array[IslandShape] = []

## Places the islands around the main one. Call it before anything below, and again
## when one of the two has changed.
func place_around(main: IslandShape) -> void:
	_islands.clear()
	_shapes.clear()
	if !template:
		return
	var main_shore := main.get_shore_points(_MAIN_SHORE_POINTS, _WADE_DEPTH, _MIN_WIDTH)
	var shoals := main.get_shore_points(_MAIN_SHORE_POINTS, _WADE_DEPTH)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(island_seed, _SALT_COUNT))
	var amount := rng.randi_range(count.x, count.y)
	var first_angle := rng.randf() * TAU
	for i: int in amount:
		_place_island(i, first_angle + TAU * i / amount, TAU / amount, main, main_shore, shoals)
	_sort_by_size()

## Middle (x and y) and reach (z) of every island, the largest one first. No land of
## an island is farther from its middle than its reach.
func get_islands() -> Array[Vector3]:
	return _islands

## Height of one island's land and the sea floor around it, the index is the one in
## get_islands().
func get_height(index: int, x: float, z: float) -> float:
	var island := _islands[index]
	return _shapes[index].get_height(x - island.x, z - island.y)

## How far from its middle an island still changes the sea floor.
func get_outer_reach(index: int) -> float:
	return _islands[index].z + _shapes[index].shore_width.y

## Part of the trees that grow here, like IslandShape.get_tree_share(), or -1 where
## there is none of these islands.
func get_tree_share(x: float, z: float) -> float:
	for i: int in _islands.size():
		var island := _islands[i]
		var at := Vector2(x - island.x, z - island.y)
		if at.length_squared() <= island.z * island.z:
			return _shapes[i].get_tree_share(at.x, at.y)
	return -1.0

# Every island has its own random numbers and its own part of the sea, so they
# spread out around the main one.
func _place_island(index: int, angle: float, sector: float, main: IslandShape,
		main_shore: PackedVector2Array, shoals: PackedVector2Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(index, island_seed, _SALT_ISLAND))
	for attempt: int in _PLACE_ATTEMPTS:
		var shape := template.duplicate() as IslandShape
		shape.island_seed = rng.randi() & 0x7FFFFFFF
		# Smaller ones fit in more places.
		var largest := lerpf(radius.y, radius.x, attempt / float(_PLACE_ATTEMPTS))
		shape.radius = rng.randf_range(radius.x, largest)
		var reach := 0.0
		for point: Vector2 in shape.get_shore_points(_SHORE_POINTS):
			reach = maxf(reach, point.length())
		# The land can reach a little out between two of the measured points.
		reach *= 1.1
		var shallows := shape.get_shore_points(_SHORE_POINTS, _WADE_DEPTH)
		var direction := Vector2.from_angle(angle + rng.randf_range(-0.4, 0.4) * sector)
		var middle := _find_middle(direction, rng.randf_range(gap.x, gap.y), shallows, main_shore)
		if !middle.is_finite() or middle.length() + reach > farthest or !_is_apart(middle, reach):
			continue
		if _get_water_width(middle, shallows, shoals) < gap.x * _MIN_SWIM:
			continue
		if _touches(main, middle, reach):
			continue
		_islands.append(Vector3(middle.x, middle.y, reach))
		_shapes.append(shape)
		return

# Moves an island along a direction until the water in between is as wide as wanted.
# INF if that doesn't work out, for example at a bay.
func _find_middle(direction: Vector2, wanted: float, shore: PackedVector2Array, main_shore: PackedVector2Array) -> Vector2:
	var distance := farthest
	for step: int in 8:
		var water := _get_water_width(direction * distance, shore, main_shore)
		distance += wanted - water
		if absf(wanted - water) < 1.0:
			return direction * distance
	return Vector2.INF

func _get_water_width(middle: Vector2, shore: PackedVector2Array, main_shore: PackedVector2Array) -> float:
	var nearest := INF
	for main_point: Vector2 in main_shore:
		var from := main_point - middle
		for point: Vector2 in shore:
			nearest = minf(nearest, from.distance_squared_to(point))
	return sqrt(nearest)

# True if the main island comes into the circle. The shore points only show its
# outside, not the sides of a bay.
func _touches(main: IslandShape, middle: Vector2, reach: float) -> bool:
	for i: int in _SHORE_POINTS:
		var at := middle + Vector2.from_angle(TAU * i / _SHORE_POINTS) * (reach + _MARGIN)
		if main.get_height(at.x, at.y) > -_WADE_DEPTH:
			return true
	return false

func _is_apart(middle: Vector2, reach: float) -> bool:
	for island: Vector3 in _islands:
		if middle.distance_to(Vector2(island.x, island.y)) < reach + island.z + spacing:
			return false
	return true

func _sort_by_size() -> void:
	var order := range(_islands.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _islands[a].z > _islands[b].z)
	var islands: Array[Vector3] = []
	var shapes: Array[IslandShape] = []
	for i: int in order:
		islands.append(_islands[i])
		shapes.append(_shapes[i])
	_islands = islands
	_shapes = shapes
