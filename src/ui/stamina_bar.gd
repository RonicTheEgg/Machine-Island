class_name StaminaBar extends Control
## Shows the local player's stamina in a small bar under the reticle. Faded out
## while the stamina is full.
## Runs on each peer for its own player only; binds itself on
## Events.local_player_ready.

## Darkens the bar while the player is too exhausted to sprint.
@export var exhausted_tint: Color = Color(0.5, 0.5, 0.5)
@export_range(0.0, 2.0, 0.05, "suffix:s") var fade_in_time: float = 0.1
@export_range(0.0, 2.0, 0.05, "suffix:s") var fade_out_time: float = 0.4

var _is_full: bool = true
var _fade: Tween = null

@onready var bar: ProgressBar = %Bar

func _ready() -> void:
	visible = false
	modulate.a = 0.0
	Events.local_player_ready.connect(_on_local_player_ready)
	Events.local_player_died.connect(hide)
	Events.local_player_respawned.connect(show)
	Events.local_player_knocked.connect(hide)
	Events.local_player_revived.connect(show)

func _on_local_player_ready(player: Player) -> void:
	var stamina := StaminaComponent.find_in(player)
	if !stamina:
		push_error("stamina bar: the player has no stamina component")
		return
	stamina.stamina_changed.connect(_on_stamina_changed)
	stamina.exhausted_changed.connect(_on_exhausted_changed)
	stamina.tree_exiting.connect(hide)
	_on_stamina_changed(stamina.stamina, stamina.max_stamina)
	_on_exhausted_changed(stamina.is_exhausted)
	visible = true

func _on_stamina_changed(current: float, maximum: float) -> void:
	bar.max_value = maximum
	bar.value = current
	var is_full := current >= maximum
	if is_full == _is_full:
		return
	_is_full = is_full
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0 if is_full else 1.0, fade_out_time if is_full else fade_in_time)

func _on_exhausted_changed(is_exhausted: bool) -> void:
	bar.modulate = exhausted_tint if is_exhausted else Color.WHITE
