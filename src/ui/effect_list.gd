class_name EffectList extends VBoxContainer
## Shows what works on the local player, like after a mushroom, with the seconds
## left. Runs on each peer for its own player only; binds itself on
## Events.local_player_ready.

@export var label_settings: LabelSettings

var _effects: StatusEffectComponent = null
var _labels: Dictionary[StatusEffectData, Label] = {}

func _ready() -> void:
	set_process(false)
	Events.local_player_ready.connect(_on_local_player_ready)

func _process(_delta: float) -> void:
	if !is_instance_valid(_effects):
		return
	var active := _effects.get_active()
	for effect: StatusEffectData in _labels:
		var left := ceili(active.get(effect, 0.0))
		@warning_ignore("integer_division")
		_labels[effect].text = "%s  %d:%02d" % [effect.message, left / 60, left % 60]

func _on_local_player_ready(player: Player) -> void:
	_effects = StatusEffectComponent.find_in(player)
	if !_effects:
		push_error("effect list: the player has no status effect component")
		return
	_effects.effects_changed.connect(_rebuild)
	_effects.tree_exiting.connect(_clear)
	_rebuild()

func _rebuild() -> void:
	_clear()
	for effect: StatusEffectData in _effects.get_active():
		var label := Label.new()
		label.label_settings = label_settings
		label.modulate = effect.color
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		_labels[effect] = label
	set_process(!_labels.is_empty())
	_process(0.0)

func _clear() -> void:
	for label: Label in _labels.values():
		label.queue_free()
	_labels.clear()
	set_process(false)
