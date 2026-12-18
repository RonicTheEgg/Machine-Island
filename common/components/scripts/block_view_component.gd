class_name BlockViewComponent extends Node
## Brings the local player's hands into view for the guard and the parry. Moves
## two anchors under the camera that the guard's arm modifiers follow, so the
## guard also works while looking up or down. Local player only, visual only.

@export var parent: Player
@export var block: BlockComponent
@export var tool_component: ToolComponent
@export var view_motion: ViewMotionComponent
## Where the hands go (children of ItemSway, with the hand bones' own axes).
@export var right_anchor: Node3D
@export var left_anchor: Node3D
## Bend the arms to the anchors. After the held item's own modifier.
@export var right_ik: HandIKModifier
@export var left_ik: HandIKModifier

## Seconds to raise or lower the hands.
@export var raise_time: float = 0.14
## Seconds a parry takes.
@export var parry_time: float = 0.45
## How far a blocked hit pushes the hands, along the camera's axes, in metres.
@export var hit_push: Vector3 = Vector3(0.02, -0.06, 0.13)

@export_group("Guard with a tool")
@export var tool_right: Transform3D = Transform3D.IDENTITY
@export var tool_left: Transform3D = Transform3D.IDENTITY

@export_group("Guard without a tool")
@export var unarmed_right: Transform3D = Transform3D.IDENTITY
@export var unarmed_left: Transform3D = Transform3D.IDENTITY

@export_group("Parry")
## Path of the right hand, from the parry clip that other players see: across to
## the left, then a sweep to the right. Hand poses along the camera's axes,
## evenly spread over the parry, and brought in front of the camera.
@export var parry_right: Array[Transform3D] = []
## Seconds the hands take from the guard to that path, and back to a guard that is
## still held. After a tap they are lowered from where the sweep ends.
@export var parry_blend_time: float = 0.09
## Where the left hand goes meanwhile. It lets go and drops out of the way.
@export var parry_left_offset: Vector3 = Vector3(-0.15, -0.5, 0.1)

var _amount: float = 0.0
var _tool_amount: float = 0.0
var _push: float = 0.0
# From 0 to 1 over a parry, 1 when none is playing.
var _parry: float = 1.0
# How far the hands are out of the guard, 0 to 1.
var _away: float = 0.0

func _ready() -> void:
	if !parent or !block or !tool_component or !view_motion or !right_anchor or !left_anchor or !right_ik or !left_ik:
		push_error("block view component is missing a reference")
		set_process(false)
		return
	right_ik.active = false
	left_ik.active = false
	set_process(parent.is_local)
	if parent.is_local:
		block.state_changed.connect(_on_state_changed)
		block.hit_blocked.connect(_on_hit_blocked)
		block.hit_parried.connect(_on_hit_parried)

func _process(delta: float) -> void:
	_parry = minf(_parry + delta / maxf(parry_time, 0.01), 1.0)
	_push = lerpf(_push, 0.0, 1.0 - exp(-11.0 * delta))
	var is_sweeping := _parry * parry_time < parry_time - parry_blend_time
	var is_up := parent.can_use_tools() and (block.is_guarding() or is_sweeping)
	var is_away := is_sweeping or (_away > 0.0 and !block.is_guarding())
	_away = move_toward(_away, 1.0 if is_away else 0.0, delta / maxf(parry_blend_time, 0.01))
	_amount = move_toward(_amount, 1.0 if is_up else 0.0, delta / maxf(raise_time, 0.01))
	right_ik.active = _amount > 0.0
	left_ik.active = _amount > 0.0
	if _amount <= 0.0:
		_away = 0.0
		_tool_amount = 1.0 if tool_component.has_tool() else 0.0
		return
	_tool_amount = move_toward(_tool_amount, 1.0 if tool_component.has_tool() else 0.0, delta / maxf(raise_time, 0.01))
	var influence := smoothstep(0.0, 1.0, _amount)
	right_ik.influence = influence
	left_ik.influence = influence

	var push := hit_push * _push
	var right := unarmed_right.interpolate_with(tool_right, _tool_amount)
	var left := unarmed_left.interpolate_with(tool_left, _tool_amount)
	if _away > 0.0 and !parry_right.is_empty():
		var away := smoothstep(0.0, 1.0, _away)
		right = right.interpolate_with(_sample_parry(), away)
		left.origin += parry_left_offset * away
	right_anchor.transform = right.translated(push)
	left_anchor.transform = left.translated(push)

static func find_in(node: Node) -> BlockViewComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is BlockViewComponent:
			return child as BlockViewComponent
	return null

# A tap that hits something is one movement, not two.
func _play_parry() -> void:
	if _parry >= 1.0:
		_parry = 0.0

func _on_state_changed(state: BlockComponent.State) -> void:
	if state == BlockComponent.State.TAPPED:
		_play_parry()
	elif state == BlockComponent.State.STAGGERED:
		_parry = 1.0
		view_motion.play_guard_hit(2.5)

func _on_hit_blocked() -> void:
	_push = 1.0
	view_motion.play_guard_hit(1.0)

func _on_hit_parried() -> void:
	_play_parry()
	view_motion.play_guard_hit(0.5)

# Where the right hand is on its parry path.
func _sample_parry() -> Transform3D:
	var at := _parry * (parry_right.size() - 1)
	var i := mini(floori(at), parry_right.size() - 1)
	return parry_right[i].interpolate_with(parry_right[mini(i + 1, parry_right.size() - 1)], at - i)
