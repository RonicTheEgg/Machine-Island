class_name HealthBar extends Control
## Shows the local player's health above the hotbar. Runs on each peer for its
## own player only; binds itself on Events.local_player_ready.

## How long the bar takes to slide to a new value, in seconds.
@export var slide_time: float = 0.2

var _tween: Tween = null

@onready var bar: ProgressBar = %Bar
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
	bar.value = health.health
	visible = true

func _on_health_changed(current: int, maximum: int) -> void:
	_show_health(current, maximum)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(bar, "value", float(current), slide_time)

func _show_health(current: int, maximum: int) -> void:
	bar.max_value = maximum
	value_label.text = str(current)
