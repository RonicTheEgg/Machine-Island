class_name StaminaComponent extends Node
## Holds stamina and refills it after a short rest. Other components spend it
## with drain(). Runs only on the peer that controls the parent, like movement;
## nothing is synced, so on other peers it stays full and must not be read.

## Owning peer only.
signal stamina_changed(current: float, maximum: float)
## Owning peer only. Emitted when stamina runs out, and again once enough is back.
signal exhausted_changed(is_exhausted: bool)

@export var parent: Player
## Refills the stamina on a respawn.
@export var death: DeathComponent
@export_range(1.0, 1000.0, 1.0) var max_stamina: float = 100.0
## Time without spending before it refills.
@export_range(0.0, 60.0, 0.1, "suffix:s") var refill_delay: float = 1.0
## Stamina that comes back per second.
@export_range(0.0, 1000.0, 0.5) var refill_rate: float = 20.0
## Part of the maximum that has to be back after running out, before it can be
## spent by choice again. Stops sprinting from stuttering at 0.
@export_range(0.0, 1.0, 0.05) var recover_share: float = 0.2

var stamina: float = 0.0
var is_exhausted: bool = false

var _wait_left: float = 0.0

func _ready() -> void:
	stamina = max_stamina
	if !parent or !death:
		push_error("stamina component is missing a reference")
		set_physics_process(false)
		return
	set_physics_process(parent.is_local)
	if parent.is_local:
		death.respawned.connect(restore)

# In the physics step, because movement spends it there.
func _physics_process(delta: float) -> void:
	if stamina >= max_stamina:
		return
	_wait_left -= delta
	if _wait_left <= 0.0:
		_change(stamina + refill_rate * delta)

static func find_in(node: Node) -> StaminaComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is StaminaComponent:
			return child as StaminaComponent
	return null

## Owning peer only. False after running out, until enough is back. Ask before
## something the player chooses to do, like sprinting.
func can_spend() -> bool:
	return !is_exhausted and stamina > 0.0

## Owning peer only. Takes stamina, down to 0, and restarts the refill delay.
## Also works while exhausted, for things that tire the player regardless.
func drain(amount: float) -> void:
	if !parent or !parent.is_local or amount <= 0.0:
		return
	_wait_left = refill_delay
	_change(stamina - amount)

## Owning peer only. Gives some back at once. The refill delay keeps running.
func recover(amount: float) -> void:
	if parent and parent.is_local and amount > 0.0:
		_change(stamina + amount)

## Owning peer only. Fills it up at once.
func restore() -> void:
	_wait_left = 0.0
	_change(max_stamina)

func _change(value: float) -> void:
	var new_stamina := clampf(value, 0.0, max_stamina)
	if new_stamina != stamina:
		stamina = new_stamina
		stamina_changed.emit(stamina, max_stamina)
	if !is_exhausted and stamina <= 0.0:
		_set_exhausted(true)
	elif is_exhausted and stamina > 0.0 and stamina >= max_stamina * recover_share:
		_set_exhausted(false)

func _set_exhausted(value: bool) -> void:
	is_exhausted = value
	exhausted_changed.emit(is_exhausted)
