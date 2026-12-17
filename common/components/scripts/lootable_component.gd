class_name LootableComponent extends Node
## Marks a collision body as a container and shows it closed or open. Put it
## under the body. Every peer; LootRegistryComponent decides when it opens.

@export var closed_model: Node3D
@export var open_model: Node3D
@export var open_sound: SoundData

## The same for this container on every peer. Set by LootFieldComponent, like data.
var id: int = -1
var data: LootData = null
var is_open: bool = false

func _ready() -> void:
	if !closed_model or !open_model:
		push_error("lootable component is missing a reference")

static func find_in(node: Node) -> LootableComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is LootableComponent:
			return child as LootableComponent
	return null

## animate is off for containers that were opened before they were built here.
func show_open(animate: bool) -> void:
	if is_open:
		return
	is_open = true
	closed_model.visible = false
	open_model.visible = true
	if !animate:
		return
	OneShotSound.play_at(open_sound, open_model.get_parent(), open_model.global_position)
	# Squash and spring back.
	var full_scale := open_model.scale
	open_model.scale = full_scale * Vector3(1.12, 0.75, 1.12)
	create_tween().tween_property(open_model, "scale", full_scale, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
