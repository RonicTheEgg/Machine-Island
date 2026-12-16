# res://src/resources/item_definitions/item_data.gd
class_name ItemData extends Resource

enum Type {
	RESOURCE,
	WEAPON,
	BUILD,
	CONSUMABLE,
}

@export var item_name: String = ""
@export var stack_size: int = 64
@export var item_type: Type = Type.RESOURCE
@export var icon: Texture2D
@export_file("*.tscn") var world_scene_path: String = ""
## Visual only: no physics, scripts or synchronizer.
@export var held_scene: PackedScene
@export var held_position: Vector3 = Vector3.ZERO
@export var held_rotation: Vector3 = Vector3.ZERO
