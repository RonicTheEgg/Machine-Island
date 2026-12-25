class_name HealthBar extends Control
## Shows the local player's health above the hotbar. Lost health stays white for a
## moment, and health that comes back shows green before the bar fills up to it.
## Runs on each peer for its own player only; binds itself on
## Events.local_player_ready.

const _LOSS_STYLE: StringName = &"HealthBarLoss"
const _GAIN_STYLE: StringName = &"HealthBarGain"

## How long the health itself takes to drop to a new value, in seconds.
@export var slide_time: float = 0.1
## How long the white or green part stands still before it goes.
@export_range(0.0, 3.0, 0.05, "suffix:s") var trail_delay: float = 0.45
@export_range(0.0, 3.0, 0.05, "suffix:s") var trail_time: float = 0.4

var _tween: Tween = null

## The health. Its background is empty, so the trail behind it can be seen.
@onready var bar: ProgressBar = %Bar
@onready var trail: ProgressBar = %Trail
@onready var value_label: Label = %ValueLabel

func _ready() -> void:
	visible = false
	Events.local_player_ready.connect(_on_local_player_ready)
	Events.local_player_died.connect(hide)
	Events.local_player_respawned.connect(show)
	# KnockedHud shows the bleed bar in its place.
	Events.local_player_knocked.connect(hide)
	Events.local_player_revived.connect(show)

func _on_local_player_ready(player: Player) -> void:
	var health := HealthComponent.find_in(player)
	if !health:
		push_error("health bar: the player has no health component")
		return
	health.health_changed.connect(_on_health_changed)
	health.tree_exiting.connect(hide)
	_show_health(health.health, health.max_health)
	_jump_to(health.health)
	visible = true

func _on_health_changed(current: int, maximum: int) -> void:
	_show_health(current, maximum)
	if _tween:
		_tween.kill()
	# Nobody sees it while it is hidden, like at a respawn.
	if !visible:
		_jump_to(current)
	elif current < bar.value:
		_show_loss(current)
	else:
		_show_gain(current)

func _show_health(current: int, maximum: int) -> void:
	bar.max_value = maximum
	trail.max_value = maximum
	value_label.text = str(current)

func _jump_to(value: float) -> void:
	bar.value = value
	trail.value = value

# The health drops at once, the white part follows. More damage meanwhile adds to it.
func _show_loss(current: int) -> void:
	if trail.theme_type_variation != _LOSS_STYLE:
		trail.theme_type_variation = _LOSS_STYLE
		trail.value = bar.value
	_tween = create_tween()
	_tween.tween_property(bar, "value", float(current), slide_time)
	_tween.tween_interval(trail_delay)
	_tween.tween_property(trail, "value", float(current), trail_time)

# The green part is there at once, the health follows.
func _show_gain(current: int) -> void:
	trail.theme_type_variation = _GAIN_STYLE
	trail.value = current
	_tween = create_tween()
	_tween.tween_interval(trail_delay)
	_tween.tween_property(bar, "value", float(current), trail_time)
