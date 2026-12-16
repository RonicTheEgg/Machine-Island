class_name InteractionComponent extends Node

enum InteractionType {
	ITEM,
}

@export var parent: Node3D
@export var interaction_type: InteractionType = InteractionType.ITEM
@export var item_data: ItemData
@export var quantity: int = 1
## Durability the item is picked up with. -1 means a new item. The host sends it
## with the pickup, so it does not need to be synced.
@export var durability: int = -1

signal item_collected(item: Node)

func _ready() -> void:
	var body := parent as RigidBody3D
	if body and NetworkHandler.using_multiplayer and !multiplayer.is_server():
		body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		body.freeze = true

static func find_in(node : Node) -> InteractionComponent:
	if node == null:
		return null
	for child : Node in node.find_children("*", "", true, false):
		if child is InteractionComponent:
			return child as InteractionComponent
	return null

func interact() -> void:
	match interaction_type:
		InteractionType.ITEM:
			_collect_item()

func _collect_item() -> void:
	if not parent:
		push_error("No parent assigned to interaction component")
		return
	item_collected.emit(parent)
