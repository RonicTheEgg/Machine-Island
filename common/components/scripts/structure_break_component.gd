class_name StructureBreakComponent extends Node
## Lets players hit a structure until it breaks. Every peer: the sound of a hit.
## Server: drops part of what it cost and removes it. Components that hold
## something of their own drop it on HealthComponent.died too.

@export var parent: Structure
@export var health: HealthComponent
@export var hit_sound: SoundData
@export var break_sound: SoundData

func _ready() -> void:
	if !parent or !parent.data or !health:
		push_error("structure break component is missing a reference")
		return
	health.damaged.connect(_on_damaged)
	if !NetworkHandler.using_multiplayer or multiplayer.is_server():
		health.died.connect(_on_died)

static func find_in(node: Node) -> StructureBreakComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is StructureBreakComponent:
			return child as StructureBreakComponent
	return null

# Every peer. The structure is about to go, so the last sound hangs on what it
# stands in.
func _on_damaged(_amount: int, _kind: HealthComponent.DamageKind) -> void:
	var is_broken := health.health <= 0
	var holder: Node = parent.get_parent() if is_broken else parent
	OneShotSound.play_at(break_sound if is_broken else hit_sound, holder, parent.global_position + Vector3.UP * 0.5)

# Server and singleplayer. HealthComponent.died fires once.
func _on_died() -> void:
	if parent.entity_spawner:
		for cost: ItemCost in parent.data.costs:
			parent.entity_spawner.scatter_item(cost.item, parent.data.get_refund(cost), parent.global_position)
	parent.queue_free()
