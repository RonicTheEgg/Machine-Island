class_name ItemData extends Resource

enum Type {
	RESOURCE,
	WEAPON,
	BUILD,
	COSUMABLE,
}

@export var item_name : String
@export var stack_size : int = 64
@export var item_type : Type
@export var icon : Texture2D
