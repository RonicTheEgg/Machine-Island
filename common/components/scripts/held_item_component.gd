class_name HeldItemComponent extends Node
## Shows the model of the selected hotbar item in the player's right hand, and
## plays the equip sound when it becomes a tool.
## Runs on every peer; only the local player picks the item, others receive
## held_item_path by sync. The local player's hand is also brought into view and
## swung by moving view_anchor, which hand_ik follows.

## Emitted on every peer when the held item changes (also to empty hands).
signal held_item_changed

## Middle of the closed fist, relative to the RightHand bone.
const FIST: Vector3 = Vector3(0.0, 0.16, -0.06)

# The chop is the hand path of the third-person attack animation, sampled every
# 0.05 of its length: offsets in metres and turns as rotation vectors in degrees
# (axis times angle), both along the camera's axes and relative to the rest grip.
const _CHOP_STEP: float = 0.05
const _CHOP_OFFSETS: Array[Vector3] = [
	Vector3(0.000, -0.001, -0.001),
	Vector3(0.034, 0.027, -0.088),
	Vector3(0.067, 0.133, -0.228),
	Vector3(0.097, 0.319, -0.300),
	Vector3(0.100, 0.481, -0.283),
	Vector3(0.083, 0.573, -0.248),
	Vector3(0.064, 0.598, -0.277),
	Vector3(0.050, 0.531, -0.451),
	Vector3(-0.030, 0.323, -0.629),
	Vector3(-0.117, 0.038, -0.593),
	Vector3(-0.123, -0.110, -0.399),
	Vector3(-0.107, -0.120, -0.291),
	Vector3(-0.073, -0.101, -0.223),
	Vector3(-0.047, -0.077, -0.153),
	Vector3(-0.029, -0.052, -0.088),
	Vector3(-0.009, -0.031, -0.039),
	Vector3(0.004, -0.016, -0.001),
	Vector3(0.010, -0.006, 0.027),
	Vector3(0.012, -0.001, 0.010),
	Vector3(0.007, -0.000, -0.003),
]
const _CHOP_TURNS: Array[Vector3] = [
	Vector3(0.0, -0.0, -0.0),
	Vector3(19.5, -3.5, 2.4),
	Vector3(43.9, -6.7, 4.3),
	Vector3(71.6, -8.4, 6.2),
	Vector3(93.9, -7.1, 7.3),
	Vector3(107.6, -3.8, 6.9),
	Vector3(108.0, -1.0, 5.1),
	Vector3(86.6, -2.1, 3.6),
	Vector3(51.9, 1.3, 2.7),
	Vector3(14.5, 5.8, 1.9),
	Vector3(-10.4, 4.1, 0.2),
	Vector3(-17.1, 3.2, -0.5),
	Vector3(-18.0, 3.4, 0.1),
	Vector3(-17.0, 2.3, -0.3),
	Vector3(-14.5, 1.0, -0.9),
	Vector3(-10.5, 0.5, -0.5),
	Vector3(-6.6, 0.2, 0.0),
	Vector3(-3.2, 0.1, 0.5),
	Vector3(1.0, -0.1, 0.7),
	Vector3(1.7, -0.2, 0.5),
]

# Parts of a punch: the arm leaves the view, plays the punch animation, and comes
# back. Together 1.
const _PUNCH_RELEASE: float = 0.15
const _PUNCH_HOLD: float = 0.5
const _PUNCH_RETURN: float = 0.35

# Eating: how far the hand moves to the mouth, and up and down with every bite, in
# metres along the camera's axes.
const _MOUTH_OFFSET: Vector3 = Vector3(-0.3, 0.08, 0.05)
const _BITE_OFFSET: Vector3 = Vector3(0.0, -0.05, 0.03)
# Drinking: how far the hand moves up in front of the mouth, and how far the bottle
# tips back, further with every gulp, in degrees around the camera's right axis.
const _DRINK_OFFSET: Vector3 = Vector3(-0.35, 0.3, -0.25)
const _DRINK_TURN: float = 85.0
const _GULP_TURN: float = 100.0
## How long the hand takes to the mouth, in seconds. EatComponent times the bite
## sounds with these.
const EAT_MOVE_TIME: float = 0.25
## Bites in one meal.
const EAT_BITES: int = 4

@export var parent: Player
@export var inventory: InventoryComponent
## BoneAttachment3D on RightHand. Holds the item on every peer.
@export var hand_anchor: Node3D
## Where the local player's hand is held in first person (child of Camera3D).
@export var view_anchor: Node3D
## Moves the local player's arm to view_anchor. Stays off for remote players.
@export var hand_ik: HandIKModifier
## Played when the hand takes a tool.
@export var equip_sound: SoundData
## Your own equip sound is this much quieter than other players'.
@export var local_volume_db: float = -4.0

## ItemData resource path, "" for empty hands. Replicated.
@export var held_item_path: String = "":
	set(value):
		if value == held_item_path:
			return
		held_item_path = value
		if is_node_ready():
			_update_visual()
			held_item_changed.emit()
			_play_equip()

var _visual: Node3D = null
var _held_item: ItemData = null
var _is_shown: bool = true
# PaddlePoseComponent places the item.
var _is_posed: bool = false
var _swing_tween: Tween = null
var _view_rest: Transform3D = Transform3D.IDENTITY
# Off while the player spawns, so the starting items make no sound.
var _can_play_equip: bool = false

func _ready() -> void:
	if !parent or !inventory or !view_anchor or !hand_anchor or !hand_ik:
		push_error("held item component is missing a reference")
		set_process(false)
		return
	_view_rest = view_anchor.transform
	hand_ik.active = false
	if parent.is_local:
		inventory.inventory_changed.connect(_refresh_selection)
		inventory.hotbar_selection_changed.connect(_on_hotbar_selection_changed)
		_refresh_selection()
	_update_visual()
	get_tree().create_timer(1.0).timeout.connect(func() -> void: _can_play_equip = true)

# Every peer. Hides the item while the hands are busy (knocked, carrying,
# reviving, swimming). A dead body keeps it until its items drop.
func _process(_delta: float) -> void:
	var shown := parent.is_dead or parent.can_use_tools()
	if shown == _is_shown:
		return
	_is_shown = shown
	if _visual:
		_visual.visible = shown
	update_hand()

static func find_in(node: Node) -> HeldItemComponent:
	return ComponentFinder.find(node, HeldItemComponent) as HeldItemComponent

## The item in this player's hand, or null for empty hands. Works on every peer.
func get_held_item() -> ItemData:
	return _held_item

## Every peer. The model in the hand, or null.
func get_visual() -> Node3D:
	return _visual

## Every peer. The scale of the held model, or 1 with empty hands.
func get_grip_scale() -> float:
	if !_held_item:
		return 1.0
	return _held_item.held_scale * (_held_item.view_scale if parent.is_local else 1.0)

## Every peer. While posed, PaddlePoseComponent places the item and the arm plays
## the animation, also in first person. Afterwards it is back in the grip.
func set_posed(is_posed: bool) -> void:
	_is_posed = is_posed
	if !is_posed and _visual and _held_item:
		_place_in_grip()
	update_hand()

## Local player only: swings the first-person item. A punch lets go of the view,
## so the arm plays the same punch animation as with empty hands. Remote players
## swing through the AnimationComponent.
func play_swing(duration: float, punch: bool) -> void:
	if !parent.is_local:
		return
	if _swing_tween:
		_swing_tween.kill()
	view_anchor.transform = _view_rest
	_swing_tween = create_tween()
	if punch:
		_swing_tween.tween_property(hand_ik, "influence", 0.0, duration * _PUNCH_RELEASE)
		_swing_tween.tween_interval(duration * _PUNCH_HOLD)
		_swing_tween.tween_property(hand_ik, "influence", 1.0, duration * _PUNCH_RETURN).set_trans(Tween.TRANS_SINE)
		return
	hand_ik.influence = 1.0
	for i in _CHOP_OFFSETS.size() - 1:
		_add_swing_pose(_CHOP_OFFSETS[i], _chop_turn(_CHOP_TURNS[i]), duration * _CHOP_STEP, Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)
	_add_swing_pose(Vector3.ZERO, Basis.IDENTITY, duration * _CHOP_STEP, Tween.TRANS_SINE, Tween.EASE_IN_OUT)

## Local player only: holds the item at the mouth and bites or gulps, for duration
## seconds or until stop_eat().
func play_eat(duration: float, is_drink: bool = false) -> void:
	if !parent.is_local:
		return
	if _swing_tween:
		_swing_tween.kill()
	hand_ik.influence = 1.0
	_swing_tween = create_tween()
	var offset := _DRINK_OFFSET if is_drink else _MOUTH_OFFSET
	var bite_offset := offset if is_drink else offset + _BITE_OFFSET
	var turn := _chop_turn(Vector3.RIGHT * _DRINK_TURN) if is_drink else Basis.IDENTITY
	var bite_turn := _chop_turn(Vector3.RIGHT * _GULP_TURN) if is_drink else Basis.IDENTITY
	_add_swing_pose(offset, turn, EAT_MOVE_TIME, Tween.TRANS_SINE, Tween.EASE_OUT)
	var bite := get_bite_time(duration) * 0.5
	for i: int in EAT_BITES:
		_add_swing_pose(bite_offset, bite_turn, bite, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		_add_swing_pose(offset, turn, bite, Tween.TRANS_SINE, Tween.EASE_IN_OUT)

## How long one bite of a meal takes, up and down.
static func get_bite_time(duration: float) -> float:
	return maxf(duration - EAT_MOVE_TIME, 0.1) / EAT_BITES

## Local player only. Back to the normal grip.
func stop_eat() -> void:
	if !parent.is_local:
		return
	if _swing_tween:
		_swing_tween.kill()
	_swing_tween = create_tween()
	_add_swing_pose(Vector3.ZERO, Basis.IDENTITY, EAT_MOVE_TIME, Tween.TRANS_SINE, Tween.EASE_IN_OUT)

## Every peer. Brings the local player's hand into view while it holds an item.
## Call it after the player died or respawned, because a body's arm hangs free.
func update_hand() -> void:
	hand_ik.active = parent.is_local and !_is_posed and _visual != null and parent.can_use_tools()

# Moves the hand to its rest pose plus an offset in metres and a turn, both along
# the camera's axes (right, up, backwards).
func _add_swing_pose(offset: Vector3, turn: Basis, duration: float, transition: Tween.TransitionType, ease_type: Tween.EaseType) -> void:
	var pose := Transform3D(turn * _view_rest.basis, _view_rest.origin + offset)
	_swing_tween.tween_property(view_anchor, "transform", pose, duration).set_trans(transition).set_ease(ease_type)

# Turns a rotation vector in degrees (axis times angle) into a basis.
func _chop_turn(rotation_vector: Vector3) -> Basis:
	var angle: float = rotation_vector.length()
	if angle < 0.001:
		return Basis.IDENTITY
	return Basis(rotation_vector / angle, deg_to_rad(angle))

func _on_hotbar_selection_changed(_index: int) -> void:
	_refresh_selection()

func _refresh_selection() -> void:
	var index: int = inventory.selected_hotbar_index
	if index >= inventory.slots.size() or inventory.slots[index].is_empty():
		held_item_path = ""
		return
	held_item_path = inventory.slots[index].item_data.resource_path

func _play_equip() -> void:
	if !_can_play_equip or !_held_item or !_held_item.tool_data:
		return
	OneShotSound.play_at(equip_sound, parent, hand_anchor.global_position, local_volume_db if parent.is_local else 0.0)

func _update_visual() -> void:
	if _visual:
		_visual.queue_free()
		_visual = null
	_held_item = null
	hand_ik.active = false
	if held_item_path.is_empty():
		return
	var data := load(held_item_path) as ItemData
	_held_item = data
	if !data or !data.held_scene:
		return
	_visual = data.held_scene.instantiate() as Node3D
	_visual.visible = _is_shown
	hand_anchor.add_child(_visual)
	_place_in_grip()
	update_hand()

# Scale around the fist, so the grip stays where it is.
func _place_in_grip() -> void:
	var view_scale := _held_item.view_scale if parent.is_local else 1.0
	_visual.position = FIST + (_held_item.held_position - FIST) * view_scale
	_visual.rotation_degrees = _held_item.held_rotation
	_visual.scale = Vector3.ONE * get_grip_scale()
