class_name StatusEffectComponent extends Node
## Runs what works on a player for a while: healing, poison, speed, stamina, luck.
## Server and singleplayer: starts effects, deals the healing and the poison.
## Owning client: is told once when one starts, and counts down by itself. It needs
## them for moving and for the HUD. Other peers don't know them.

## Server and owning peer. An effect started, ran out, or all of them were cleared.
signal effects_changed

## Time between two hits of poison.
const POISON_INTERVAL: float = 1.0

@export var parent: Player
@export var health: HealthComponent
@export var heal_over_time: HealOverTimeComponent

# Server and owning peer. The time left of every effect.
var _active: Dictionary[StatusEffectData, float] = {}
# Server. Poison that is due but not yet a whole health.
var _poison_due: float = 0.0
var _poison_wait: float = 0.0

func _ready() -> void:
	set_process(false)
	if !parent or !health or !heal_over_time:
		push_error("status effect component is missing a reference")
		return
	if _is_server():
		# Also when the player is knocked.
		health.died.connect(clear)

func _process(delta: float) -> void:
	var poison := _find(StatusEffectData.Kind.POISON)
	if poison and _is_server():
		_run_poison(poison, minf(delta, _active[poison]))
	var has_ended := false
	for effect: StatusEffectData in _active.keys():
		_active[effect] -= delta
		if _active[effect] <= 0.0:
			_active.erase(effect)
			has_ended = true
	if has_ended:
		_changed()

static func find_in(node: Node) -> StatusEffectComponent:
	return ComponentFinder.find(node, StatusEffectComponent) as StatusEffectComponent

## Server and singleplayer. Starts an effect. It replaces one of the same kind.
func add(effect: StatusEffectData) -> void:
	if !_is_server() or !effect or parent.is_dead or parent.is_knocked:
		return
	if effect.kind == StatusEffectData.Kind.HEALING:
		heal_over_time.add(roundi(effect.strength), effect.duration)
	elif effect.kind == StatusEffectData.Kind.POISON:
		_poison_due = 0.0
		_poison_wait = POISON_INTERVAL
	_start(effect)
	if !parent.is_local:
		_receive_effect.rpc_id(parent.get_multiplayer_authority(), effect.resource_path)

## Server and singleplayer. Ends all effects.
func clear() -> void:
	if !_is_server() or _active.is_empty():
		return
	_clear_all()
	if !parent.is_local:
		_receive_clear.rpc_id(parent.get_multiplayer_authority())

## Server and owning peer. The strength of a kind, 0 while there is none.
func get_strength(kind: StatusEffectData.Kind) -> float:
	var effect := _find(kind)
	return effect.strength if effect else 0.0

## Server and owning peer. Every effect with the seconds it has left. Read only.
func get_active() -> Dictionary[StatusEffectData, float]:
	return _active

func _is_server() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

func _find(kind: StatusEffectData.Kind) -> StatusEffectData:
	for effect: StatusEffectData in _active:
		if effect.kind == kind:
			return effect
	return null

func _start(effect: StatusEffectData) -> void:
	var old := _find(effect.kind)
	if old:
		_active.erase(old)
	_active[effect] = effect.duration
	_changed()

func _clear_all() -> void:
	_active.clear()
	_changed()

func _changed() -> void:
	set_process(!_active.is_empty())
	effects_changed.emit()

# Server and singleplayer. Unlike raw food it can take the last health.
func _run_poison(poison: StatusEffectData, delta: float) -> void:
	_poison_due += poison.strength / poison.duration * delta
	_poison_wait -= delta
	if _poison_wait > 0.0 and _active[poison] > delta:
		return
	_poison_wait += POISON_INTERVAL
	# The small bit makes up for the rounding of many frames.
	var amount := floori(_poison_due + 0.01)
	_poison_due -= amount
	health.apply_damage(amount, HealthComponent.DamageKind.POISON)

# Owning client. any_peer, because a player's nodes belong to its owner.
@rpc("any_peer", "call_remote", "reliable")
func _receive_effect(path: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and parent.is_local:
		_start(load(path) as StatusEffectData)

# Owning client.
@rpc("any_peer", "call_remote", "reliable")
func _receive_clear() -> void:
	if multiplayer.get_remote_sender_id() == 1 and parent.is_local:
		_clear_all()
