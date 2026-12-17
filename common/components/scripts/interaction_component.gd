class_name InteractionComponent extends Node
## Marks something the player can interact with. For items it holds what is picked
## up. Every peer; the server owns quantity and syncs it.

signal item_collected(item: Node)
## Emitted on every peer, also when the synced quantity arrives.
signal quantity_changed(quantity: int)

enum InteractionType {
	ITEM,
}

@export var parent: Node3D
@export var interaction_type: InteractionType = InteractionType.ITEM
@export var item_data: ItemData
@export var quantity: int = 1:
	set(value):
		if value == quantity:
			return
		quantity = value
		quantity_changed.emit(quantity)
## Durability the item is picked up with. -1 means a new item. The host sends it
## with the pickup, so it does not need to be synced.
@export var durability: int = -1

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
