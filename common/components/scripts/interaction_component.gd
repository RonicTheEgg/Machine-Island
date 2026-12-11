class_name InteractionComponent
extends Node

enum InteractionType {
	ITEM,
}

@export var parent: Node3D
@export var interaction_type: InteractionType = InteractionType.ITEM
@export var item_data: ItemData
@export var quantity: int = 1

signal item_collected(item: Node)

func interact() -> void:
	match interaction_type:
		InteractionType.ITEM:
			_collect_item()

func _collect_item() -> void:
	if not parent:
		push_error("No parent assigned to interaction component")
		return
	item_collected.emit(parent)
