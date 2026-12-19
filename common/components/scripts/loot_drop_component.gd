class_name LootDropComponent extends Node
## Drops what an enemy leaves behind when it dies: its EnemyData's drop, as many
## as its size gives. Server only, through the EntitySpawner.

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
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is LootDropComponent:
			return child as LootDropComponent
	return null

# HealthComponent.died fires once, until the health is restored.
func _on_died() -> void:
	if !parent.entity_spawner or parent.data.drop_scene_path.is_empty():
		return
	for i: int in variation.drop_count:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
		var velocity := direction * throw_speed * randf_range(0.5, 1.0) + Vector3.UP * throw_up
		parent.entity_spawner.spawn_dropped_item(parent.data.drop_scene_path, parent.global_position + Vector3.UP * drop_height, velocity, 1)
