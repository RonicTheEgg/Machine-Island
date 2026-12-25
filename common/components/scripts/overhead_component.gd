class_name OverheadComponent extends Node3D
## Stays above a player's head, lower while it lies down, and carries what floats
## there: the name tag and the chat popup. Every peer, visual only. Not shown for
## the player's own body or in singleplayer.

@export var parent: Player
## The visual model, which moves smoother than the body.
@export var visual: Node3D
@export_range(0.0, 6.0, 0.05, "suffix:m") var standing_height: float = 3.2
@export_range(0.0, 6.0, 0.05, "suffix:m") var lying_height: float = 1.3
## How fast it moves between the two. Higher is faster.
@export var follow_speed: float = 6.0

var _height: float = 0.0

func _ready() -> void:
	top_level = true
	_height = standing_height
	if !parent or !visual:
		push_error("overhead component is missing a reference")
	if !is_used():
		visible = false
		set_process(false)

func _process(delta: float) -> void:
	var goal := lying_height if parent.is_knocked or parent.is_dead else standing_height
	_height = lerpf(_height, goal, 1.0 - exp(-follow_speed * delta))
	global_position = visual.global_position + Vector3.UP * _height

static func find_in(node: Node) -> OverheadComponent:
	return ComponentFinder.find(node, OverheadComponent) as OverheadComponent

## False for the player's own body, so what hangs here can stay off.
func is_used() -> bool:
	return parent != null and visual != null and !parent.is_local
