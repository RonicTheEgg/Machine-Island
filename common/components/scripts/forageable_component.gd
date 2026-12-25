class_name ForageableComponent extends Node
## Marks a collision body as a wild plant and shows it ripe or picked. Put it
## under the body. Every peer; ForageRegistryComponent decides when it changes.

@export var ripe_model: Node3D
## Shown until it is ripe again. Without one the whole plant is gone.
@export var picked_model: Node3D
## Only there while the plant is, so nothing can look at one that is gone.
@export var pick_shape: CollisionShape3D

## The same for this plant on every peer. Set by ForageFieldComponent, like data.
var id: int = -1
var data: ForageData = null
var is_ripe: bool = true

func _ready() -> void:
	if !ripe_model or !pick_shape:
		push_error("forageable component is missing a reference")

static func find_in(node: Node) -> ForageableComponent:
	return ComponentFinder.find(node, ForageableComponent) as ForageableComponent

## animate is off for plants that changed before they were built here.
func show_ripe(ripe: bool, animate: bool) -> void:
	if ripe == is_ripe:
		return
	is_ripe = ripe
	ripe_model.visible = ripe
	if picked_model:
		picked_model.visible = !ripe
	pick_shape.set_deferred(&"disabled", !ripe)
	if !animate:
		return
	if !ripe:
		OneShotSound.play_at(data.pick_sound, ripe_model.get_parent(), ripe_model.global_position)
	var shown := ripe_model if ripe else picked_model
	if shown:
		_shake(shown)

func _shake(model: Node3D) -> void:
	var full_scale := model.scale
	model.scale = full_scale * Vector3(1.08, 0.88, 1.08)
	create_tween().tween_property(model, "scale", full_scale, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
