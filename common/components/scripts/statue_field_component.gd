@tool
class_name StatueFieldComponent extends Node
## Places the statues: some on the main island, the rest on the largest isolated
## ones, one on each. They are landmarks, so they always exist and don't stream.
## Editor and every peer; generated from the world seed, so nothing is synced.

const ROOT: String = "Statues"
const ATTEMPTS: int = 1500
## Directions the ground is measured in around a spot.
const DIRECTIONS: int = 8
# Keeps these random numbers apart from the other generators.
const _SALT: int = 6

@export var terrain: Terrain
@export var statue_scene: PackedScene
@export var statue_seed: int = 0:
	set(value):
		statue_seed = value
		rebuild()

@export_group("Count")
## Ids 0 and up.
@export_range(0, 10) var on_main_island: int = 1:
	set(value):
		on_main_island = value
		rebuild()
## Their ids come after those on the main island.
@export_range(0, 10) var on_isolated_islands: int = 3:
	set(value):
		on_isolated_islands = value
		rebuild()

@export_group("Placement")
## Those on the main island are this far from its middle, where the players start.
@export var main_distance: Vector2 = Vector2(150.0, 330.0):
	set(value):
		main_distance = value
		rebuild()
## Free space around the middle of a statue: no trunks, rocks or anything else.
@export_range(1.0, 20.0, 0.5, "suffix:m") var radius: float = 4.0:
	set(value):
		radius = value
		rebuild()
## Most the ground may rise or fall under the statue. The flattest spot is taken if
## there is none.
@export_range(0.05, 5.0, 0.05, "suffix:m") var max_step: float = 0.5:
	set(value):
		max_step = value
		rebuild()

# Relative to the terrain, filled by _generate(). A statue without a spot is
# missing, so the ids of the others stay the same.
var _generated: bool = false
var _transforms: Dictionary[int, Transform3D] = {}

func _ready() -> void:
	if !terrain or !statue_scene:
		push_error("statue field component is missing a reference")
		return
	terrain.shape_changed.connect(rebuild)
	rebuild()

static func find_in(node: Node) -> StatueFieldComponent:
	return ComponentFinder.find(node, StatueFieldComponent) as StatueFieldComponent

## Drops all statues and places them again with the current settings.
func rebuild() -> void:
	_generated = false
	if is_node_ready() and terrain:
		terrain.clear_chunks(ROOT)
		# Several values can change at once.
		_build.call_deferred()

func get_statue_ids() -> Array[int]:
	_generate()
	return _transforms.keys()

## Global transform of a statue. It looks along its z axis.
func get_statue_transform(id: int) -> Transform3D:
	_generate()
	return terrain.global_transform * _transforms[id]

## The statue, or null if there is none with this id.
func get_statue(id: int) -> Node3D:
	return terrain.get_node_or_null("%s/statue_%d" % [ROOT, id]) as Node3D

## True if a circle (relative to the terrain) touches no statue's free space.
func is_clear(at: Vector2, other_radius: float) -> bool:
	_generate()
	for statue: Transform3D in _transforms.values():
		if at.distance_to(Vector2(statue.origin.x, statue.origin.z)) < radius + other_radius:
			return false
	return true

func _build() -> void:
	if !is_inside_tree() or terrain.has_node(ROOT):
		return
	_generate()
	# Created in code with no owner, so it isn't saved into the scene.
	var root := Node3D.new()
	root.name = ROOT
	terrain.add_child(root)
	for id: int in _transforms:
		var statue := statue_scene.instantiate() as Node3D
		statue.name = "statue_%d" % id
		statue.transform = _transforms[id]
		root.add_child(statue)

# Each statue has its own random numbers.
func _generate() -> void:
	if _generated:
		return
	_generated = true
	_transforms.clear()
	if !terrain or !terrain.shape:
		return
	for id: int in on_main_island:
		_place_statue(id, Vector2.ZERO, main_distance)
	var islands := terrain.get_isolated_islands()
	for i: int in mini(on_isolated_islands, islands.size()):
		_place_statue(on_main_island + i, Vector2(islands[i].x, islands[i].y), Vector2(0.0, islands[i].z))

# Somewhere between two distances from the middle of an island.
func _place_statue(id: int, middle: Vector2, distance: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(id, statue_seed, _SALT))
	var spot := Vector2.INF
	var spot_step := INF
	for attempt: int in ATTEMPTS:
		var away := sqrt(lerpf(distance.x * distance.x, distance.y * distance.y, rng.randf()))
		var at := middle + Vector2.from_angle(rng.randf() * TAU) * away
		var step := _get_step(at)
		if step >= spot_step or !terrain.is_clear_of_trees(at, radius) or !is_clear(at, radius):
			continue
		spot = at
		spot_step = step
		if step <= max_step:
			break
	if !spot.is_finite():
		push_warning("no room for statue %d on this island" % id)
		return
	# The lowest ground under it, so no edge floats.
	var origin := Vector3(spot.x, terrain.get_height(spot.x, spot.y), spot.y)
	for around: Vector2 in _get_ring(spot):
		origin.y = minf(origin.y, terrain.get_height(around.x, around.y))
	# Those on the isolated islands look at the main one.
	var yaw := rng.randf() * TAU if middle.is_zero_approx() else atan2(-spot.x, -spot.y)
	_transforms[id] = Transform3D(Basis(Vector3.UP, yaw), origin)

# How uneven the ground around a spot is. INF if a part of it is beach or sea.
func _get_step(at: Vector2) -> float:
	var middle := terrain.get_height(at.x, at.y)
	if middle < terrain.get_land_floor() or middle > terrain.tree_max_height:
		return INF
	var step := 0.0
	for around: Vector2 in _get_ring(at):
		var height := terrain.get_height(around.x, around.y)
		if height < terrain.get_land_floor():
			return INF
		step = maxf(step, absf(height - middle))
	return step

# The statue's foot is about half as wide as its free space.
func _get_ring(at: Vector2) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i: int in DIRECTIONS:
		ring.append(at + Vector2.from_angle(TAU * i / DIRECTIONS) * radius * 0.5)
	return ring
