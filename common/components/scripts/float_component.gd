class_name FloatComponent extends Node
## Lets a body float up to the water's surface and stay there, with a splash when
## it falls in. Every peer, because every peer simulates items by itself. Once it
## lies still, SettleComponent freezes it.

@export var parent: RigidBody3D
## How far the middle of the body stays below the surface, in metres.
@export var depth: float = 0.05
## How fast it rises, in m/s.
@export var rise_speed: float = 2.0
## How fast the water slows it down. Higher is faster.
@export var drag: float = 4.0
@export var splash_sound: SoundData
## Falling in slower than this makes no splash, in m/s.
@export var splash_speed: float = 2.0

var _water: WaterComponent = null
var _gravity_scale: float = 1.0
var _was_in_water: bool = false

func _ready() -> void:
	if !parent:
		push_error("float component is missing its parent")
		set_physics_process(false)
		return
	_gravity_scale = parent.gravity_scale

func _physics_process(delta: float) -> void:
	if parent.freeze:
		return
	if !is_instance_valid(_water):
		_water = WaterComponent.find_for(self)
		if _water == null:
			return
	var too_deep := _water.get_depth(parent.global_position) - depth
	var in_water := too_deep > 0.0
	if in_water and !_was_in_water and -parent.linear_velocity.y > splash_speed:
		OneShotSound.play_at(splash_sound, parent.get_parent(), parent.global_position)
	_was_in_water = in_water
	parent.gravity_scale = 0.0 if in_water else _gravity_scale
	if in_water:
		var goal := Vector3.UP * minf(too_deep * 3.0, rise_speed)
		parent.linear_velocity = parent.linear_velocity.lerp(goal, 1.0 - exp(-drag * delta))

static func find_in(node: Node) -> FloatComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is FloatComponent:
			return child as FloatComponent
	return null
