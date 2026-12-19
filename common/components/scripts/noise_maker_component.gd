class_name NoiseMakerComponent extends Node
## Lets enemies hear a player: swinging, getting hurt and sprinting make noise.
## Server only, from what it already knows (accepted swings, damage and the
## synced position), so nothing new is sent.

## How long the position is watched before the speed is worked out, in seconds.
const _CHECK_INTERVAL: float = 0.5

@export var parent: Player
@export var tool_component: ToolComponent
@export var health: HealthComponent
## How far a swing or getting hurt can be heard, in metres.
@export_range(0.0, 200.0, 1.0, "suffix:m") var fight_radius: float = 30.0
## How far sprinting can be heard, in metres.
@export_range(0.0, 200.0, 1.0, "suffix:m") var sprint_radius: float = 15.0
## Faster than this counts as sprinting. Walking is 5 m/s, sprinting 8.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var sprint_speed: float = 6.5

var _last_position: Vector3 = Vector3.INF
var _watched: float = 0.0

func _ready() -> void:
	set_process(false)
	if !parent or !tool_component or !health:
		push_error("noise maker component is missing a reference")
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return
	tool_component.tool_used.connect(_make_fight_noise.unbind(1))
	health.damaged.connect(_on_damaged)
	set_process(true)

func _process(delta: float) -> void:
	_watched += delta
	if _watched < _CHECK_INTERVAL:
		return
	var moved := parent.global_position - _last_position
	moved.y = 0.0
	var speed := moved.length() / _watched if _last_position.is_finite() else 0.0
	_last_position = parent.global_position
	_watched = 0.0
	if speed > sprint_speed and _can_be_heard() and !parent.is_swimming:
		SensesComponent.make_noise(parent, parent.global_position, sprint_radius)

static func find_in(node: Node) -> NoiseMakerComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is NoiseMakerComponent:
			return child as NoiseMakerComponent
	return null

# Starving is silent.
func _on_damaged(_amount: int, kind: HealthComponent.DamageKind) -> void:
	if kind != HealthComponent.DamageKind.HUNGER:
		_make_fight_noise()

func _make_fight_noise() -> void:
	if _can_be_heard():
		SensesComponent.make_noise(parent, parent.global_position, fight_radius)

func _can_be_heard() -> bool:
	return !parent.is_dead and !parent.is_knocked
