class_name LootDropComponent extends Node
## Drops what an enemy leaves behind when it dies: its EnemyData's drop, as many
## as its size gives, and its bonus drops. Server only, through the EntitySpawner.

@export var parent: Zombie
@export var health: HealthComponent
@export var variation: BodyVariationComponent
@export var throw_speed: float = 2.0
@export var throw_up: float = 3.0
## Where the items come out, above the feet.
@export var drop_height: float = 1.2

func _ready() -> void:
	if !parent or !parent.data or !health or !variation:
		push_error("loot drop component is missing a reference")
		return
	if !NetworkHandler.using_multiplayer or multiplayer.is_server():
		health.died.connect(_on_died)

static func find_in(node: Node) -> LootDropComponent:
	return ComponentFinder.find(node, LootDropComponent) as LootDropComponent

# HealthComponent.died fires once, until the health is restored.
func _on_died() -> void:
	if !parent.entity_spawner:
		return
	if !parent.data.drop_scene_path.is_empty():
		_drop(parent.data.drop_scene_path, variation.drop_count)
	for bonus: BonusDrop in parent.data.bonus_drops:
		var amount := bonus.roll()
		if amount > 0:
			_drop(bonus.item.world_scene_path, amount)

# Server and singleplayer. Throws them up out of the body, one by one.
func _drop(scene_path: String, amount: int) -> void:
	for i: int in amount:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		var velocity := direction * throw_speed * randf_range(0.5, 1.0) + Vector3.UP * throw_up
		parent.entity_spawner.spawn_dropped_item(scene_path, parent.global_position + Vector3.UP * drop_height, velocity, 1)
