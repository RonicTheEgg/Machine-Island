class_name HeldItemComponent extends Node
## Shows the model of the selected hotbar item. Runs on every peer; only the
## local player picks the item, others receive held_item_path by sync.

@export var parent: Player
@export var inventory: InventoryComponent
## Used by the local player (child of Camera3D).
@export var view_anchor: Node3D
## Used for remote players (BoneAttachment3D on RightHand).
@export var hand_anchor: Node3D

## ItemData resource path, "" for empty hands. Replicated.
@export var held_item_path: String = "":
	set(value):
		if value == held_item_path:
			return
		held_item_path = value
		if is_node_ready():
			_update_visual()

var _visual: Node3D = null

func _ready() -> void:
	if !parent or !inventory or !view_anchor or !hand_anchor:
		push_error("held item component is missing a reference")
		return
	if parent.is_local:
		inventory.inventory_changed.connect(_refresh_selection)
		inventory.hotbar_selection_changed.connect(_on_hotbar_selection_changed)
		_refresh_selection()
	_update_visual()

static func find_in(node: Node) -> HeldItemComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HeldItemComponent:
			return child as HeldItemComponent
	return null

func _on_hotbar_selection_changed(_index: int) -> void:
	_refresh_selection()

func _refresh_selection() -> void:
	var index: int = inventory.selected_hotbar_index
	if index >= inventory.slots.size() or inventory.slots[index].is_empty():
		held_item_path = ""
		return
	held_item_path = inventory.slots[index].item_data.resource_path

func _update_visual() -> void:
	if _visual:
		_visual.queue_free()
		_visual = null
	if held_item_path.is_empty():
		return
	var data := load(held_item_path) as ItemData
	if !data or !data.held_scene:
		return
	var anchor: Node3D = view_anchor if parent.is_local else hand_anchor
	_visual = data.held_scene.instantiate() as Node3D
	anchor.add_child(_visual)
	_visual.position = data.held_position
	_visual.rotation_degrees = data.held_rotation
