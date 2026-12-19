class_name ZombieDrownComponent extends Node
## Drowns a zombie that stays in deep water too long. Server only. The time
## builds up while it swims and runs out twice as fast on dry land.

@export var parent: Zombie
@export var health: HealthComponent

# Seconds spent swimming, less what it recovered.
var _time: float = 0.0

func _ready() -> void:
	set_physics_process(false)
	if !parent or !health:
		push_error("zombie drown component is missing a reference")
		return
	set_physics_process(!NetworkHandler.using_multiplayer or multiplayer.is_server())

func _physics_process(delta: float) -> void:
	if parent.is_dead:
		return
	if !parent.is_swimming:
		_time = maxf(_time - delta * 2.0, 0.0)
		return
	_time += delta
	if _time >= parent.data.drown_time:
		_time = 0.0
		health.apply_damage(health.health, HealthComponent.DamageKind.DROWN)

static func find_in(node: Node) -> ZombieDrownComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ZombieDrownComponent:
			return child as ZombieDrownComponent
	return null
