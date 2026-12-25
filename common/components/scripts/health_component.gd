class_name HealthComponent extends Node
## Holds the health of anything that can be hurt.
## Server and singleplayer: the only place health changes.
## Every other peer: receives each change, so any peer can read it.

## Every peer. Emitted after every change.
signal health_changed(current: int, maximum: int)
## Every peer. Emitted after damage, with the health that was lost and where it
## came from.
signal damaged(amount: int, kind: DamageKind)
## Server and singleplayer only. Emitted once, until restore() is called.
signal died
## Server and singleplayer only. Damage that arrived at 0 health, for a knocked
## player's bleed.
signal hit_at_zero(amount: int)

## Where damage comes from. Only effects use it, like which hurt sound plays.
enum DamageKind {
	HIT,
	FALL,
	DROWN,
	## Starving or raw food.
	HUNGER,
	POISON,
}

@export_range(1, 1000) var max_health: int = 100
## Off for things. Hits on them don't sound like flesh, and there is nobody to
## block.
@export var is_creature: bool = true

## Read only. Use apply_damage(), heal() and restore() to change it.
var health: int = 0
## Server and singleplayer. Damage does nothing while it is true.
var is_invulnerable: bool = false

var _is_dead: bool = false

func _enter_tree() -> void:
	health = max_health

func _ready() -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_state.rpc_id(1)

static func find_in(node: Node) -> HealthComponent:
	return ComponentFinder.find(node, HealthComponent) as HealthComponent

## Server and singleplayer. Returns the health that was lost.
func apply_damage(amount: int, kind: DamageKind = DamageKind.HIT) -> int:
	if !_is_in_charge() or amount <= 0 or is_invulnerable:
		return 0
	if _is_dead:
		hit_at_zero.emit(amount)
		return 0
	var lost := mini(amount, health)
	_is_dead = lost == health
	_change(health - lost, lost, kind)
	if _is_dead:
		died.emit()
	return lost

## Server and singleplayer. Does nothing for the dead.
func heal(amount: int) -> void:
	if !_is_in_charge() or _is_dead or amount <= 0 or health == max_health:
		return
	_change(mini(health + amount, max_health), 0)

## Server and singleplayer. Back to amount health (full by default), also from
## death.
func restore(amount: int = -1) -> void:
	if !_is_in_charge():
		return
	_is_dead = false
	_change(max_health if amount < 0 else clampi(amount, 1, max_health), 0)

func _is_in_charge() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# Server and singleplayer.
func _change(new_health: int, lost: int, kind: DamageKind = DamageKind.HIT) -> void:
	_show_change(new_health, lost, kind)
	if NetworkHandler.using_multiplayer:
		_receive_change.rpc(new_health, lost, kind)

func _show_change(new_health: int, lost: int, kind: DamageKind) -> void:
	health = new_health
	health_changed.emit(health, max_health)
	if lost > 0:
		damaged.emit(lost, kind)

# Other peers. Sends the health itself, so the next change fixes a lost packet.
# any_peer, because a player's nodes belong to its owner and not to the server.
@rpc("any_peer", "call_remote", "reliable")
func _receive_change(new_health: int, lost: int, kind: DamageKind) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_show_change(new_health, lost, kind)

# Server. For a peer that just got this node, because the health may not be full.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server() and health != max_health:
		_receive_change.rpc_id(multiplayer.get_remote_sender_id(), health, 0, DamageKind.HIT)
