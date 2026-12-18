class_name FallDamageComponent extends Node
## Hurts the player when it lands too fast.
## Owning peer: reports hard landings, because only it simulates the movement.
## Server: works out the damage. The landing speed itself is not verified.

@export var parent: Player
@export var movement: MovementComponent
@export var health: HealthComponent
## Landing at this speed or slower is free. 11 m/s is a fall of about 6 m; a
## normal jump lands at 7 m/s.
@export_range(0.0, 100.0, 0.5, "suffix:m/s") var safe_speed: float = 11.0
## Landing at this speed costs full health. 22 m/s is a fall of about 25 m.
@export_range(0.0, 100.0, 0.5, "suffix:m/s") var deadly_speed: float = 22.0

func _ready() -> void:
	if !parent or !movement or !health:
		push_error("fall damage component is missing a reference")
		return
	if parent.is_local:
		movement.landed.connect(_on_landed)

static func find_in(node: Node) -> FallDamageComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is FallDamageComponent:
			return child as FallDamageComponent
	return null

func get_damage(speed: float) -> int:
	if speed <= safe_speed:
		return 0
	return ceili(clampf(inverse_lerp(safe_speed, deadly_speed, speed), 0.0, 1.0) * health.max_health)

# Owning peer.
func _on_landed(speed: float) -> void:
	if get_damage(speed) <= 0:
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_report_landing.rpc_id(1, speed)
	else:
		health.apply_damage(get_damage(speed), HealthComponent.DamageKind.FALL)

# Server. Only the player's owner may report its landings.
@rpc("any_peer", "call_remote", "reliable")
func _report_landing(speed: float) -> void:
	if !multiplayer.is_server() or !is_finite(speed):
		return
	if multiplayer.get_remote_sender_id() == parent.get_multiplayer_authority():
		health.apply_damage(get_damage(speed), HealthComponent.DamageKind.FALL)
