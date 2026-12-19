class_name ZombieSwimComponent extends Node
## Floats a zombie in deep water and works out how it moves there. Every peer:
## sets Zombie.is_swimming from the body's own position, so nothing is synced.
## Server: WalkerComponent asks for the velocity. A dead body floats too, lying
## on the surface.

# Closer than this to floating counts as floating, in metres. Leaving takes more,
# so the state doesn't flicker at the shore.
const ENTER_MARGIN: float = 0.1
const LEAVE_MARGIN: float = 0.3

@export var parent: Zombie
## How deep the feet hang while swimming, in metres.
@export var float_depth: float = 2.1
## The same for a dead body lying on the water.
@export var lying_depth: float = 0.3
## How fast the body rises to the surface, in m/s.
@export var rise_speed: float = 3.0
## How fast the water slows a body down. Higher is faster.
@export var drag: float = 4.0
## How far ahead of itself a swimmer heads for the shore, in metres.
@export_range(1.0, 50.0, 1.0, "suffix:m") var shore_distance: float = 8.0

var _water: WaterComponent = null

func _ready() -> void:
	# Before the walker, in the same step.
	process_physics_priority = -1
	if !parent:
		push_error("zombie swim component is missing its parent")
		set_physics_process(false)

func _physics_process(_delta: float) -> void:
	var goal := _get_goal_depth()
	var margin := minf(LEAVE_MARGIN, goal * 0.6) if parent.is_swimming else ENTER_MARGIN
	parent.is_swimming = _get_depth() >= goal - margin

static func find_in(node: Node) -> ZombieSwimComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ZombieSwimComponent:
			return child as ZombieSwimComponent
	return null

## Every peer. True while the zombie floats.
func is_swimming() -> bool:
	return parent.is_swimming

## Server. The speed it can keep up in the water, for a wanted speed on land.
func limit_speed(speed: float) -> float:
	return minf(speed, parent.data.swim_speed)

## Server. The next velocity in the water. wanted is the horizontal velocity it
## asks for. The current pushes it back towards the island.
func get_velocity(velocity: Vector3, wanted: Vector3, delta: float) -> Vector3:
	var goal := wanted
	if _water and !parent.is_dead:
		goal += _water.get_current(parent.global_position)
	goal.y = clampf((_get_depth() - _get_goal_depth()) * 3.0, -rise_speed, rise_speed)
	return velocity.lerp(goal, 1.0 - exp(-drag * delta))

## Server. A point towards the island, where the water gets shallower. INF in a
## level without water.
func get_shore_point() -> Vector3:
	if !is_instance_valid(_water):
		_water = WaterComponent.find_for(self)
	if _water == null:
		return Vector3.INF
	var toward := _water.get_center() - parent.global_position
	toward.y = 0.0
	return parent.global_position + toward.normalized() * shore_distance

func _get_goal_depth() -> float:
	return lying_depth if parent.is_dead else float_depth

# Of the feet. -INF in a level without water.
func _get_depth() -> float:
	# The level loads after the first zombie and can be replaced.
	if !is_instance_valid(_water):
		_water = WaterComponent.find_for(self)
	return _water.get_depth(parent.global_position) if _water else -INF
