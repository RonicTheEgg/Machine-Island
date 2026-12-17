class_name StackLabelComponent extends Node
## Shows how many items a dropped stack holds, floating above it. Hidden for a
## single item. Every peer, visual only; the quantity is already synced.

@export var parent: Node3D
@export var interaction: InteractionComponent
## Height above the item's middle, in metres.
@export var height: float = 0.65

@onready var label: Label3D = %Label3D

func _ready() -> void:
	if !parent or !interaction:
		push_error("stack label component is missing a reference")
		set_process(false)
		return
	interaction.quantity_changed.connect(_update_text)
	_update_text(interaction.quantity)

# The item rolls, so the label can't just be its child.
func _process(_delta: float) -> void:
	label.global_position = parent.global_position + Vector3.UP * height

static func find_in(node: Node) -> StackLabelComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is StackLabelComponent:
			return child as StackLabelComponent
	return null

func _update_text(quantity: int) -> void:
	label.text = str(quantity)
	label.visible = quantity > 1
	set_process(label.visible)
	if label.visible:
		_process(0.0)
