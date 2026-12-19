class_name CookingViewComponent extends Node
## Shows the food that hangs over a fire. Every peer, visual only; follows
## CookingComponent.

@export var cooking: CookingComponent
## Where the first and the last piece hang, at their top edge.
@export var first_hook: Node3D
@export var last_hook: Node3D
@export var food_scale: float = 0.55
## Half the length of the food models, so that they hang from their edge.
@export var half_length: float = 0.288

var _shown: Array[ItemData] = []
var _models: Array[Node3D] = []

func _ready() -> void:
	if !cooking or !first_hook or !last_hook:
		push_error("cooking view component is missing a reference")
		return
	_shown.resize(cooking.slot_count)
	_models.resize(cooking.slot_count)
	cooking.slots_changed.connect(_refresh)

static func find_in(node: Node) -> CookingViewComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is CookingViewComponent:
			return child as CookingViewComponent
	return null

func _refresh() -> void:
	for i: int in cooking.slots.size():
		var item := cooking.slots[i]
		if item == _shown[i]:
			continue
		_shown[i] = item
		if _models[i]:
			_models[i].queue_free()
			_models[i] = null
		if item and item.held_scene:
			_models[i] = _hang(item, i)

# The models lie flat, so they are stood on end.
func _hang(item: ItemData, index: int) -> Node3D:
	var model := item.held_scene.instantiate() as Node3D
	first_hook.get_parent().add_child(model)
	var share := float(index) / maxi(cooking.slot_count - 1, 1)
	model.scale = Vector3.ONE * food_scale
	model.rotation.x = PI / 2.0
	model.position = first_hook.position.lerp(last_hook.position, share) + Vector3.DOWN * half_length * food_scale
	return model
