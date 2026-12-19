class_name HungerBar extends Control
## Shows the local player's hunger above the hotbar, next to the health bar. Runs
## on each peer for its own player only; binds itself on Events.local_player_ready.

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
	Events.local_player_knocked.connect(hide)
	Events.local_player_revived.connect(show)

func _on_local_player_ready(player: Player) -> void:
	var hunger := HungerComponent.find_in(player)
	if !hunger:
		push_error("hunger bar: the player has no hunger component")
		return
	hunger.hunger_changed.connect(_on_hunger_changed)
	hunger.tree_exiting.connect(hide)
	_show_hunger(hunger.hunger, hunger.max_hunger)
	bar.value = hunger.hunger
	visible = true

func _on_hunger_changed(current: int, maximum: int) -> void:
	_show_hunger(current, maximum)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(bar, "value", float(current), slide_time)

func _show_hunger(current: int, maximum: int) -> void:
	bar.max_value = maximum
	value_label.text = str(current)
