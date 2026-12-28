class_name SwimComponent extends Node
## Keeps the player afloat in deep water and works out how it moves there.
## Every peer: sets Player.is_swimming from the body's own position, so nothing
## is synced. Owning peer: MovementComponent and CrawlComponent ask it for the
## velocity, and it spends the stamina. A knocked or dead body floats too, flat
## on the surface.

# Closer than this to floating counts as floating, in metres. Leaving takes more,
# so the state doesn't flicker at the shore.
const ENTER_MARGIN: float = 0.1
const LEAVE_MARGIN: float = 0.3

@export var parent: Player
@export var stamina: StaminaComponent
@export var knock: KnockComponent
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var swim_speed: float = 3.0
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var sprint_speed: float = 5.0
## How long full stamina lasts in deep water, also while only floating.
@export_range(1.0, 600.0, 1.0, "suffix:s") var swim_time: float = 30.0
## Sprinting tires this many times as fast.
@export_range(1.0, 10.0, 0.1) var sprint_cost_factor: float = 1.3
## How deep the feet hang while swimming. The eyes are about 2.45 m above them.
@export var float_depth: float = 2.1
## The same for a body lying on the water (knocked or dead).
@export var lying_depth: float = 0.3
## How fast the body rises to the surface, in m/s.
@export var rise_speed: float = 3.0
## How fast the water slows a body down. Higher is faster.
@export var drag: float = 4.0

var _water: WaterComponent = null

func _ready() -> void:
	# Before the components that read is_swimming in the same step.
	process_physics_priority = -1
	if !parent or !stamina or !knock:
		push_error("swim component is missing a reference")
		set_physics_process(false)

func _physics_process(_delta: float) -> void:
	# A carried body hangs on its carrier (CarriedFollowComponent).
	# A flying god goes through the water too, and a rider is above it.
	if knock.carrier != null or parent.is_riding or (parent.is_god and !parent.is_dead):
		parent.is_swimming = false
		return
	var goal := _get_goal_depth()
	var margin := minf(LEAVE_MARGIN, goal * 0.6) if parent.is_swimming else ENTER_MARGIN
	parent.is_swimming = _get_depth() >= goal - margin

static func find_in(node: Node) -> SwimComponent:
	return ComponentFinder.find(node, SwimComponent) as SwimComponent

## Every peer. True where the water carries a standing player, whether or not it
## floats yet. Falling into it doesn't hurt.
func is_in_deep_water() -> bool:
	return _get_depth() >= float_depth - ENTER_MARGIN

## Owning peer. The next velocity in the water. wanted is the horizontal velocity
## the player asks for.
func get_velocity(velocity: Vector3, wanted: Vector3, delta: float) -> Vector3:
	var goal := wanted
	if _water and !parent.is_dead:
		goal += _water.get_current(parent.global_position)
	goal.y = clampf((_get_depth() - _get_goal_depth()) * 3.0, -rise_speed, rise_speed)
	return velocity.lerp(goal, 1.0 - exp(-drag * delta))

## Owning peer. Spends the stamina for one step in the water.
func tire(is_sprinting: bool, delta: float) -> void:
	var cost := stamina.max_stamina / swim_time
	stamina.drain(cost * (sprint_cost_factor if is_sprinting else 1.0) * delta)

func _get_goal_depth() -> float:
	return lying_depth if parent.is_dead or parent.is_knocked else float_depth

# Of the feet. -INF in a level without water.
func _get_depth() -> float:
	# The level loads after the first player and can be replaced.
	if !is_instance_valid(_water):
		_water = WaterComponent.find_for(self)
	return _water.get_depth(parent.global_position) if _water else -INF
