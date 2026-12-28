class_name WaterComponent extends Node
## The level's sea: how deep a position is under it, and the current that keeps
## swimmers near the island. Place it under the Terrain. Every peer; the sea is
## the same everywhere, so nothing is synced.

const GROUP: StringName = &"water"

@export var terrain: Terrain
## Distance from the middle of the island where the current starts, in metres.
@export var current_start: float = 710.0
## Distance where the current is at full strength. Keep it inside the map.
@export var current_end: float = 750.0
## Full strength, back towards the island. Faster than anyone can swim, so
## nobody gets past it.
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var current_speed: float = 7.0

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if !terrain:
		push_error("water component is missing its terrain")

static func find_in(node: Node) -> WaterComponent:
	return ComponentFinder.find(node, WaterComponent) as WaterComponent

## The water of the loaded level, or null in a level without any. For things that
## are not part of the level (players, items).
static func find_for(node: Node) -> WaterComponent:
	if node == null or !node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(GROUP) as WaterComponent

## Metres below the surface. Negative above it.
func get_depth(position: Vector3) -> float:
	if !terrain:
		return -INF
	return terrain.global_position.y + terrain.sea_level - position.y

## Global height of the surface.
func get_surface() -> float:
	return terrain.global_position.y + terrain.sea_level if terrain else -INF

## Metres of water between the surface and the ground at a position. Negative on
## land. Works anywhere on the map, also where the ground isn't solid here.
func get_water_depth(position: Vector3) -> float:
	return get_surface() - terrain.get_ground_height(position) if terrain else -INF

## The middle of the island, where the current leads.
func get_center() -> Vector3:
	return terrain.global_position if terrain else Vector3.ZERO

## The middle of the island whose shore is closest to a position: the main one or an
## isolated one. For whoever wants to get out of the water.
func get_nearest_island(position: Vector3) -> Vector3:
	if !terrain or !terrain.shape:
		return get_center()
	var at := terrain.to_local(position)
	var nearest := Vector2.ZERO
	var distance := Vector2(at.x, at.z).length() - terrain.shape.radius
	for island: Vector3 in terrain.get_isolated_islands():
		var middle := Vector2(island.x, island.y)
		var to_shore := middle.distance_to(Vector2(at.x, at.z)) - island.z
		if to_shore < distance:
			nearest = middle
			distance = to_shore
	return terrain.to_global(Vector3(nearest.x, 0.0, nearest.y))

## Horizontal velocity of the water at a position. Grows with the distance.
func get_current(position: Vector3) -> Vector3:
	if !terrain:
		return Vector3.ZERO
	var out := position - terrain.global_position
	out.y = 0.0
	var strength := clampf(inverse_lerp(current_start, current_end, out.length()), 0.0, 1.0)
	return -out.normalized() * strength * current_speed
