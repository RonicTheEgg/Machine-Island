class_name HealthRegenComponent extends Node
## Slowly heals up to a limit after a while without damage. Server and
## singleplayer only; HealthComponent tells the other peers.

@export var health: HealthComponent
## Optional. A hungry body doesn't heal by itself.
@export var hunger: HungerComponent
## Time without damage before healing starts.
@export_range(0.0, 60.0, 0.5, "suffix:s") var delay: float = 8.0
## Time it takes to get 1 health back.
@export_range(0.1, 60.0, 0.1, "suffix:s") var seconds_per_health: float = 3.0
## Part of the maximum health it heals up to. The rest needs food or potions.
@export_range(0.0, 1.0, 0.05) var limit: float = 0.5

var _wait_left: float = 0.0

func _ready() -> void:
	if !health:
		push_error("health regen component is missing its health component")
		set_process(false)
		return
	set_process(!NetworkHandler.using_multiplayer or multiplayer.is_server())
	health.damaged.connect(_on_damaged)

# One small packet per health point, and only while healing.
func _process(delta: float) -> void:
	if health.health >= floori(health.max_health * limit):
		return
	if hunger and hunger.is_hungry():
		return
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_wait_left = seconds_per_health
	health.heal(1)

static func find_in(node: Node) -> HealthRegenComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HealthRegenComponent:
			return child as HealthRegenComponent
	return null

func _on_damaged(_amount: int, _kind: HealthComponent.DamageKind) -> void:
	_wait_left = delay
