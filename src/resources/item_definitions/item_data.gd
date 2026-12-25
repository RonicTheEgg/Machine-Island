# res://src/resources/item_definitions/item_data.gd
class_name ItemData extends Resource

enum Type {
	RESOURCE,
	WEAPON,
	BUILD,
	CONSUMABLE,
	TOOL,
}

@export var item_name: String = ""
@export var stack_size: int = 64
@export var item_type: Type = Type.RESOURCE
@export var icon: Texture2D
@export_file("*.tscn") var world_scene_path: String = ""
## Visual only: no physics, scripts or synchronizer.
@export var held_scene: PackedScene
## Placement relative to the RightHand bone (+Y to the fingers, -X to the thumb,
## -Z out of the palm). The same for every player, also in first person.
@export var held_position: Vector3 = Vector3.ZERO
@export var held_rotation: Vector3 = Vector3.ZERO
@export var held_scale: float = 1.0
## Extra scale in first person only, where the item is much closer to the camera.
@export var view_scale: float = 1.0
## Set for tools only. Tools should have a stack_size of 1.
@export var tool_data: ToolData
## Set for food and drinks only.
@export var food_data: FoodData

## Durability of a new item. 0 means it never breaks.
func get_max_durability() -> int:
	return tool_data.max_durability if tool_data else 0
