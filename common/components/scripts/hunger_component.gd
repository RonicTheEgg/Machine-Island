class_name HungerComponent extends Node
## Holds how well fed a player is. It goes down over time, faster while sprinting,
## and an empty one costs health down to a limit.
## Server and singleplayer: the only place it changes. The owning client is told
## about every whole point, for its HUD and prompts. Other peers don't know it.

## Server and owning peer.
signal hunger_changed(current: int, maximum: int)

## How long the position is watched before the speed is worked out, in seconds.
const _CHECK_INTERVAL: float = 0.5

@export var parent: Player
@export var health: HealthComponent
## Fills the hunger on a respawn.
@export var death: DeathComponent
@export_range(1, 1000) var max_hunger: int = 100
## How long a full one lasts without sprinting.
@export_range(1.0, 7200.0, 1.0, "suffix:s") var full_time: float = 900.0
## How many times faster it goes down while sprinting.
@export_range(1.0, 10.0, 0.1) var sprint_factor: float = 2.0
## Faster than this counts as sprinting. Walking is 5 m/s, sprinting 8.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var sprint_speed: float = 6.5
## Below this part the player is hungry and health stops coming back by itself.
@export_range(0.0, 1.0, 0.05) var hungry_share: float = 0.25

@export_group("Starving")
@export_range(0.1, 60.0, 0.1, "suffix:s") var starve_interval: float = 4.0
@export_range(1, 100) var starve_damage: int = 2
## Starving never takes the last health below this.
@export_range(0, 100) var starve_limit: int = 10

## Server and owning peer. Read only.
var hunger: int = 0

# Server.
var _exact: float = 0.0
var _starve_left: float = 0.0
var _is_sprinting: bool = false
var _last_position: Vector3 = Vector3.INF
var _watched: float = 0.0

func _ready() -> void:
	hunger = max_hunger
	_exact = max_hunger
	set_process(false)
	if !parent or !health or !death:
		push_error("hunger component is missing a reference")
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return
	_starve_left = starve_interval
	death.respawned.connect(restore)
	set_process(true)

# Server and singleplayer. Stands still while the player is down.
func _process(delta: float) -> void:
	_watch_speed(delta)
	if parent.is_dead or parent.is_knocked:
		return
	var factor := sprint_factor if _is_sprinting else 1.0
	_set_exact(_exact - max_hunger / full_time * factor * delta)
	if _exact > 0.0:
		_starve_left = starve_interval
		return
	_starve_left -= delta
	if _starve_left <= 0.0:
		_starve_left = starve_interval
		health.apply_damage(mini(starve_damage, health.health - starve_limit), HealthComponent.DamageKind.HUNGER)

static func find_in(node: Node) -> HungerComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HungerComponent:
			return child as HungerComponent
	return null

## Server and owning peer.
func is_hungry() -> bool:
	return hunger < max_hunger * hungry_share

## Server and singleplayer.
func feed(amount: int) -> void:
	_set_exact(_exact + amount)

## Server and singleplayer. Fills it up at once.
func restore() -> void:
	_set_exact(max_hunger)

# The synced position is all the server knows about how a client moves.
func _watch_speed(delta: float) -> void:
	_watched += delta
	if _watched < _CHECK_INTERVAL:
		return
	var moved := parent.global_position - _last_position
	moved.y = 0.0
	_is_sprinting = _last_position.is_finite() and moved.length() / _watched > sprint_speed
	_last_position = parent.global_position
	_watched = 0.0

# One small packet per point, so the next one fixes a lost one.
func _set_exact(value: float) -> void:
	_exact = clampf(value, 0.0, max_hunger)
	var shown := ceili(_exact)
	if shown == hunger:
		return
	_show(shown)
	if NetworkHandler.using_multiplayer and !parent.is_local:
		_receive.rpc_id(parent.get_multiplayer_authority(), shown)

func _show(value: int) -> void:
	hunger = value
	hunger_changed.emit(hunger, max_hunger)

# Owning client. any_peer, because a player's nodes belong to its owner.
@rpc("any_peer", "call_remote", "reliable")
func _receive(value: int) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_show(value)
