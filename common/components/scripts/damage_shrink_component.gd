class_name DamageShrinkComponent extends Node
## Shrinks a node as it takes damage, so everyone can see how far along it is.
## Every peer; changes no game state.

## Include the collision, so it keeps matching what you see.
@export var target: Node3D
## Scale just before it breaks.
@export_range(0.1, 1.0, 0.05) var min_scale: float = 0.6
@export var shrink_time: float = 0.12

var _tween: Tween = null

func _ready() -> void:
	if !target:
		push_error("damage shrink component is missing a reference")

static func find_in(node: Node) -> DamageShrinkComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is DamageShrinkComponent:
			return child as DamageShrinkComponent
	return null

## damage is 0 (whole) to 1 (broken).
func show_damage(damage: float, animate: bool = true) -> void:
	var new_scale := Vector3.ONE * lerpf(1.0, min_scale, clampf(damage, 0.0, 1.0))
	if _tween:
		_tween.kill()
	if !animate:
		target.scale = new_scale
		return
	_tween = create_tween()
	_tween.tween_property(target, "scale", new_scale, shrink_time).set_ease(Tween.EASE_OUT)
