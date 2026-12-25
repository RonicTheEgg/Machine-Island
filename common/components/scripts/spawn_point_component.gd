class_name SpawnPointComponent extends Node
## Puts the level's spawn marker on flat land near the middle of the island, clear
## of trees. Rocks, loot and graves then keep clear of the marker. Place it in the
## level, below the Terrain. Every peer; the seed decides, so nothing is synced.

# Keeps these random numbers apart from the other generators.
const _SALT: int = 5
const _ATTEMPTS: int = 4000
# Directions the ground is measured in around a spot.
const _DIRECTIONS: int = 8

@export var terrain: Terrain
@export var marker: Marker3D
## The search starts within this distance of the middle, and widens to the other.
@export_range(10.0, 250.0, 5.0, "suffix:m") var near_distance: float = 40.0
@export_range(10.0, 250.0, 5.0, "suffix:m") var far_distance: float = 180.0
## Players appear up to this far from the marker, so the ground has to be good there.
@export_range(1.0, 10.0, 0.5, "suffix:m") var radius: float = 2.0
## Most the ground may rise or fall within the radius.
@export_range(0.05, 3.0, 0.05, "suffix:m") var max_step: float = 0.35
## Free space around the marker, measured to the middle of a trunk.
@export_range(0.0, 15.0, 0.5, "suffix:m") var tree_clearance: float = 5.0
## Optional. Its children keep their distance to the marker and are put on the
## ground there. For the test items (todo 75).
@export var followers: Node3D

func _ready() -> void:
	if !terrain or !marker:
		push_error("spawn point component is missing a reference")
		return
	_place()

static func find_in(node: Node) -> SpawnPointComponent:
	return ComponentFinder.find(node, SpawnPointComponent) as SpawnPointComponent

func _place() -> void:
	var spot := _find_spot()
	if !spot.is_finite():
		push_warning("no good spawn point on this island, keeping the level's own")
		return
	var old := marker.global_position
	marker.global_position = terrain.to_global(Vector3(spot.x, _get_highest(spot) + 0.1, spot.y))
	if !followers:
		return
	for child: Node in followers.get_children():
		var follower := child as Node3D
		if follower:
			var at := terrain.to_local(follower.global_position - old + marker.global_position)
			at.y = terrain.get_surface_height(at.x, at.z) + 0.5
			follower.global_position = terrain.to_global(at)

# Relative to the terrain. The flattest place found if none is good enough.
func _find_spot() -> Vector2:
	if !terrain.noise:
		return Vector2.INF
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(terrain.tree_seed, _SALT))
	var fallback := Vector2.INF
	var fallback_step := INF
	for attempt: int in _ATTEMPTS:
		var reach := lerpf(near_distance, far_distance, attempt / float(_ATTEMPTS))
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * reach
		var step := _get_step(at)
		if step < fallback_step:
			fallback = at
			fallback_step = step
		if step <= max_step and _is_clear_of_trees(at):
			return at
	return fallback

# How uneven the ground around a spot is. INF if a part of it is beach or sea.
func _get_step(at: Vector2) -> float:
	var middle := terrain.get_surface_height(at.x, at.y)
	if middle < terrain.get_land_floor():
		return INF
	var step := 0.0
	for around: Vector2 in _get_ring(at):
		var height := terrain.get_surface_height(around.x, around.y)
		if height < terrain.get_land_floor():
			return INF
		step = maxf(step, absf(height - middle))
	return step

# So nobody appears inside the ground on a slope.
func _get_highest(at: Vector2) -> float:
	var highest := terrain.get_surface_height(at.x, at.y)
	for around: Vector2 in _get_ring(at):
		highest = maxf(highest, terrain.get_surface_height(around.x, around.y))
	return highest

func _get_ring(at: Vector2) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i: int in _DIRECTIONS:
		ring.append(at + Vector2.from_angle(TAU * i / _DIRECTIONS) * radius)
	return ring

func _is_clear_of_trees(at: Vector2) -> bool:
	var size := Terrain.TREE_CHUNK_SIZE
	var corner := at + Vector2.ONE * Terrain.MAP_SIZE / 2.0
	var from := Vector2i(((corner - Vector2.ONE * tree_clearance) / size).floor())
	var to := Vector2i(((corner + Vector2.ONE * tree_clearance) / size).floor())
	for y: int in range(from.y, to.y + 1):
		for x: int in range(from.x, to.x + 1):
			var center := terrain.chunk_center(Vector2i(x, y), size)
			for tree: Transform3D in terrain.get_tree_transforms(Vector2i(x, y)):
				if at.distance_to(center + Vector2(tree.origin.x, tree.origin.z)) < tree_clearance:
					return false
	return true
