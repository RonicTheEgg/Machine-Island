class_name DeathScreen extends Control
## Fades in over the drone shot after the local player died, with a button to
## respawn. Runs on each peer for its own player only.

## Time to watch the drone shot before the menu appears, in seconds.
@export var delay: float = 3.0
@export var fade_time: float = 0.8
## The button works again after this long, in case the answer got lost.
@export var retry_time: float = 3.0

var _respawn: RespawnComponent = null
var _is_open: bool = false
var _tween: Tween = null

@onready var respawn_button: Button = %Respawn

func _ready() -> void:
	visible = false
	Events.local_player_ready.connect(_on_local_player_ready)
	Events.local_player_died.connect(_on_local_player_died)
	Events.local_player_respawned.connect(_on_local_player_respawned)
	Events.pause_toggled.connect(_on_pause_toggled)

func _open() -> void:
	_is_open = true
	visible = true
	respawn_button.disabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_local_player_ready(player: Player) -> void:
	_respawn = RespawnComponent.find_in(player)

func _on_local_player_died() -> void:
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_callback(_open)
	_tween.tween_property(self, "modulate:a", 1.0, fade_time)

func _on_local_player_respawned() -> void:
	if _tween:
		_tween.kill()
	_is_open = false
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# Closing the pause menu captures the mouse, but this menu still needs it.
func _on_pause_toggled(is_paused: bool) -> void:
	if _is_open and !is_paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_respawn_pressed() -> void:
	if !is_instance_valid(_respawn):
		return
	respawn_button.disabled = true
	_respawn.request_respawn()
	await get_tree().create_timer(retry_time).timeout
	respawn_button.disabled = false
