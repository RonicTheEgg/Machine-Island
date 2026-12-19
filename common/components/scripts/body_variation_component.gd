class_name BodyVariationComponent extends Node
## Gives an enemy its own size, health, damage and skin, picked from its seed and
## its EnemyData. Every peer, before the enemy enters the tree, so all peers agree
## without sending anything. Place it before the HealthComponent.

@export var parent: Zombie
@export var health: HealthComponent
## Scaled with the size.
@export var visual: Node3D
## Scaled with the size. Gets its own copy of the shape.
@export var collision: CollisionShape3D
## Gets the skin.
@export var mesh: MeshInstance3D

## Every peer. Damage of a hit with bare hands.
var damage: int = 10
## Every peer. How many items it drops when it dies.
var drop_count: int = 1
## Every peer. How much bigger than the model it is.
var body_scale: float = 1.0

func _enter_tree() -> void:
	if !parent or !parent.data or !health:
		push_error("body variation component is missing a reference")
		return
	var data := parent.data
	var rng := RandomNumberGenerator.new()
	rng.seed = parent.spawn_seed
	parent.size = rng.randf()
	health.max_health = roundi(lerpf(data.health_range.x, data.health_range.y, parent.size))
	damage = rng.randi_range(data.damage_range.x, data.damage_range.y)
	drop_count = roundi(lerpf(data.drop_range.x, data.drop_range.y, parent.size))
	body_scale = lerpf(data.scale_range.x, data.scale_range.y, parent.size)
	if visual:
		visual.scale = Vector3.ONE * body_scale
	if collision and collision.shape is CapsuleShape3D:
		var capsule := collision.shape.duplicate() as CapsuleShape3D
		capsule.radius *= body_scale
		capsule.height *= body_scale
		collision.shape = capsule
		collision.position *= body_scale
	if mesh and !data.skins.is_empty():
		mesh.material_override = data.skins[rng.randi() % data.skins.size()]

static func find_in(node: Node) -> BodyVariationComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is BodyVariationComponent:
			return child as BodyVariationComponent
	return null
