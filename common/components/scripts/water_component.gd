class_name WaterComponent extends Node
## The level's sea: how deep a position is under it, and the current that keeps
## swimmers near the island. Place it under the Terrain. Every peer; the sea is
## the same everywhere, so nothing is synced.

const GROUP: StringName = &"water"

@export var terrain: Terrain
## Distance from the middle of the island where the current starts, in metres.
@export var current_start: float = 200.0
## Distance where the current is at full strength. Keep it inside the map.
@export var current_end: float = 250.0
## Full strength, back towards the island. Faster than anyone can swim, so
## nobody gets past it.
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var current_speed: float = 7.0

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if !terrain:
		push_error("water component is missing its terrain")

static func find_in(node: Node) -> WaterComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is WaterComponent:
			return child as WaterComponent
	return null

## The water of the loaded level, or null in a level without any. For things that
## are not part of the level (players, items).
static func find_for(node: Node) -> WaterComponent:
	if node == null or !node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(GROUP) as WaterComponent

## Metres below the surface. Negative above it.
func get_depth(position: Vector3) -> float:
	if !terrain or !terrain.island_enabled:
		return -INF
	return terrain.global_position.y + terrain.sea_level - position.y

## The middle of the island, where the current leads.
func get_center() -> Vector3:
	return terrain.global_position if terrain else Vector3.ZERO

## Horizontal velocity of the water at a position. Grows with the distance.
func get_current(position: Vector3) -> Vector3:
	if !terrain:
		return Vector3.ZERO
	var out := position - terrain.global_position
	out.y = 0.0
	var strength := clampf(inverse_lerp(current_start, current_end, out.length()), 0.0, 1.0)
	return -out.normalized() * strength * current_speed
