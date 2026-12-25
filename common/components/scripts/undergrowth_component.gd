class_name UndergrowthComponent extends Node
## Tells how much the bushes slow down the body it belongs to. Runs on the peer
## that moves the body; the bushes are the same on every peer.

@export var parent: Node3D

var _field: ForageFieldComponent = null

func _ready() -> void:
	if !parent:
		push_error("undergrowth component is missing its parent")

static func find_in(node: Node) -> UndergrowthComponent:
	return ComponentFinder.find(node, UndergrowthComponent) as UndergrowthComponent

## Part of the normal speed that is left where the body stands. 1 outside of bushes.
func get_speed_factor() -> float:
	if !parent:
		return 1.0
	if !is_instance_valid(_field):
		_field = ForageFieldComponent.find_for(self)
	return _field.get_speed_factor(parent.global_position) if _field else 1.0
