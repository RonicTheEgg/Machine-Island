class_name DayLabel extends Control
## Shows which day it is in the top right corner. Runs on each peer for its own
## player only; binds itself on Events.local_player_ready.

@onready var label: Label = %Label

func _ready() -> void:
	visible = false
	Events.local_player_ready.connect(_on_local_player_ready)

func _on_local_player_ready(player: Player) -> void:
	if player.level_manager and !player.level_manager.has_level():
		await player.level_manager.level_loaded
	var clock := DayNightComponent.find_for(self)
	if !clock:
		return
	if !clock.phase_changed.is_connected(_on_phase_changed):
		clock.phase_changed.connect(_on_phase_changed)
		clock.tree_exiting.connect(hide)
	_on_phase_changed(clock.get_day(), clock.is_night())
	visible = true

func _on_phase_changed(day: int, _is_night: bool) -> void:
	label.text = "Day %d" % day
