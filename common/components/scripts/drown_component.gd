class_name DrownComponent extends Node
## Hurts a player who swims without stamina, and kills it without a knock.
## Owning peer: asks for every hit, because only it knows the stamina.
## Server: checks that the player swims, limits the rate and deals the damage.

@export var parent: Player
@export var stamina: StaminaComponent
@export var health: HealthComponent
@export var death: DeathComponent
## Health lost per interval.
@export_range(1, 100) var damage: int = 5
@export_range(0.1, 10.0, 0.1, "suffix:s") var interval: float = 1.0

# Owning peer.
var _time: float = 0.0
# Server. Earliest time (seconds) the next hit is due.
var _next_hit_time: float = 0.0

func _ready() -> void:
	if !parent or !stamina or !health or !death:
		push_error("drown component is missing a reference")
		set_physics_process(false)
		return
	set_physics_process(parent.is_local)

# Owning peer.
func _physics_process(delta: float) -> void:
	if !_can_drown() or stamina.stamina > 0.0:
		_time = 0.0
		return
	_time += delta
	if _time < interval:
		return
	_time -= interval
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_hit.rpc_id(1)
	else:
		_hit()

static func find_in(node: Node) -> DrownComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is DrownComponent:
			return child as DrownComponent
	return null

func _can_drown() -> bool:
	return parent.is_swimming and !parent.is_dead and !parent.is_knocked

# Server and singleplayer.
func _hit() -> void:
	if health.health <= damage:
		death.kill(HealthComponent.DamageKind.DROWN)
	else:
		health.apply_damage(damage, HealthComponent.DamageKind.DROWN)

# Server. Only the player's owner may report it. One hit may come early, because
# lag can bunch two together. A lost packet only skips one hit.
@rpc("any_peer", "call_remote", "reliable")
func _request_hit() -> void:
	if !multiplayer.is_server() or multiplayer.get_remote_sender_id() != parent.get_multiplayer_authority():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if !_can_drown() or now < _next_hit_time - interval:
		return
	_next_hit_time = maxf(now, _next_hit_time) + interval
	_hit()
