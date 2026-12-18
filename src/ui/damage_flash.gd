class_name DamageFlash extends TextureRect
## Flashes the screen edges red when the local player gets hurt. Runs on each
## peer for its own player only; binds itself on Events.local_player_ready.

@export var fade_time: float = 0.6
## Strength of the flash for a scratch. Losing half the health or more is 1.
@export_range(0.0, 1.0, 0.05) var min_strength: float = 0.4

var _health: HealthComponent = null
var _tween: Tween = null

func _ready() -> void:
	modulate.a = 0.0
	Events.local_player_ready.connect(_on_local_player_ready)

func _on_local_player_ready(player: Player) -> void:
	_health = HealthComponent.find_in(player)
	if _health:
		_health.damaged.connect(_on_damaged)

func _on_damaged(amount: int, _kind: HealthComponent.DamageKind) -> void:
	modulate.a = lerpf(min_strength, 1.0, minf(2.0 * amount / _health.max_health, 1.0))
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, fade_time)
