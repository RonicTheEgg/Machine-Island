class_name HealOverTimeComponent extends Node
## Gives health back bit by bit, like after a potion. Taking damage doesn't stop
## it. Server and singleplayer only; HealthComponent tells the other peers.

@export var health: HealthComponent
## Time between two bits. Every bit is one small packet to each peer.
@export_range(0.1, 5.0, 0.1, "suffix:s") var interval: float = 0.5

# Health still to come, and the time to give it in.
var _amount_left: int = 0
var _time_left: float = 0.0
var _wait_left: float = 0.0

func _ready() -> void:
	set_process(false)
	if !health:
		push_error("heal over time component is missing its health component")
		return
	health.died.connect(stop)

func _process(delta: float) -> void:
	_time_left -= delta
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_wait_left += interval
	# This bit and the ones that still fit in the time.
	var bits := maxi(roundi(_time_left / interval), 0) + 1
	var bit := ceili(float(_amount_left) / bits)
	_amount_left -= bit
	health.heal(bit)
	if _amount_left <= 0:
		stop()

static func find_in(node: Node) -> HealOverTimeComponent:
	return ComponentFinder.find(node, HealOverTimeComponent) as HealOverTimeComponent

## Server and singleplayer. Gives amount health over duration seconds, together
## with what is left from before.
func add(amount: int, duration: float) -> void:
	if !health or amount <= 0 or (NetworkHandler.using_multiplayer and !multiplayer.is_server()):
		return
	if _amount_left == 0:
		_wait_left = interval
	_amount_left += amount
	_time_left = maxf(_time_left, duration)
	set_process(true)

## Server and singleplayer. Drops what is left, also when the health runs out.
func stop() -> void:
	_amount_left = 0
	_time_left = 0.0
	set_process(false)
