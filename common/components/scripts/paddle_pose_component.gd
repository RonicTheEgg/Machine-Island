class_name PaddlePoseComponent extends Node
## Sits a rider with the paddle in the hand down and plays the paddling animation
## while it paddles. It lays the paddle through both hands. For the owner it also
## moves the camera down and back and hides the head, so the paddling is in view.
## Every peer, visual only; only is_paddling is synced.

@export var parent: Player
@export var ride: RideComponent
@export var held_item: HeldItemComponent
@export var animation_tree: AnimationTree
@export var skeleton: Skeleton3D
@export var camera_root: Node3D
## Seconds to sit down or stand up.
@export var blend_time: float = 0.3
## How far the camera goes down while seated, in metres.
@export_range(0.0, 2.0, 0.05, "suffix:m") var camera_drop: float = 0.2
## How far the camera goes back while seated, in metres. The clip leans back, so
## without this the hands and the paddle are behind the camera.
@export_range(0.0, 2.0, 0.05, "suffix:m") var camera_back: float = 0.75
## Where the upper hand holds the paddle, along the Z of its model, in the model's
## own units. The handle end of the paddle is at -5.9, the blade end at 9.
@export_range(-6.0, 9.0, 0.1) var grip_point: float = -5.1
## The other hand has to be this much higher before it becomes the upper one.
@export_range(0.0, 0.5, 0.01, "suffix:m") var swap_height: float = 0.1
## How fast the paddle swings over when the hands swap.
@export var turn_speed: float = 12.0

## Set by the owner while it paddles with the paddle. Replicated.
@export var is_paddling: bool = false

var _amount: float = 0.0
var _camera_height: float = 0.0
var _camera_forward: float = 0.0
var _right_hand: int = -1
var _left_hand: int = -1
var _head: int = -1
var _is_head_hidden: bool = false
var _right_is_upper: bool = true
# The way from the upper hand to the blade, in the space of the skeleton.
var _direction: Vector3 = Vector3.ZERO
var _is_seated: bool = false

func _ready() -> void:
	if !parent or !ride or !held_item or !animation_tree or !skeleton or !camera_root:
		push_error("paddle pose component is missing a reference")
		set_process(false)
		return
	_camera_height = camera_root.position.y
	_camera_forward = camera_root.position.z
	_right_hand = skeleton.find_bone("RightHand")
	_left_hand = skeleton.find_bone("LeftHand")
	_head = skeleton.find_bone("Head")
	skeleton.skeleton_updated.connect(_place_paddle)

func _process(delta: float) -> void:
	var seated := parent.is_riding and parent.can_use_tools() and held_item.get_held_item() == ride.paddle
	if seated != _is_seated:
		_is_seated = seated
		_direction = Vector3.ZERO
		held_item.set_posed(seated)
	if parent.is_local:
		is_paddling = seated and ride.is_holding_keys()
	_amount = move_toward(_amount, 1.0 if seated else 0.0, delta / maxf(blend_time, 0.01))
	animation_tree["parameters/Paddle/blend_amount"] = _amount
	# The stroke waits where it is while the paddler rests.
	animation_tree["parameters/PaddleSpeed/scale"] = 1.0 if is_paddling else 0.0
	if parent.is_local:
		camera_root.position.y = _camera_height - camera_drop * _amount
		camera_root.position.z = _camera_forward - camera_back * _amount
		# The camera looks along its -Z. The aim ray starts where it did, so the
		# reach stays the same.
		ride.raycast.position.z = -camera_back * _amount
		_hide_head(_amount > 0.5)

static func find_in(node: Node) -> PaddlePoseComponent:
	return ComponentFinder.find(node, PaddlePoseComponent) as PaddlePoseComponent

# Owning peer. The stroke swings the head through where the camera is, so it
# shrinks away for the owner. No animation scales bones, so this stays.
func _hide_head(is_hidden: bool) -> void:
	if is_hidden == _is_head_hidden or _head < 0:
		return
	_is_head_hidden = is_hidden
	skeleton.set_bone_pose_scale(_head, Vector3.ONE * (0.001 if is_hidden else 1.0))

# After every pose of the skeleton, so the paddle doesn't trail the hands.
func _place_paddle() -> void:
	var visual := held_item.get_visual()
	# The skeleton still updates while the level is being taken down.
	if !_is_seated or visual == null or !visual.is_inside_tree() or _right_hand < 0 or _left_hand < 0:
		return
	var right := skeleton.get_bone_global_pose(_right_hand) * HeldItemComponent.FIST
	var left := skeleton.get_bone_global_pose(_left_hand) * HeldItemComponent.FIST
	var higher := right.y - left.y if _right_is_upper else left.y - right.y
	if higher < -swap_height:
		_right_is_upper = !_right_is_upper
	var upper := right if _right_is_upper else left
	var lower := left if _right_is_upper else right
	var goal := (lower - upper).normalized()
	if _direction.is_zero_approx():
		_direction = goal
	else:
		var weight := 1.0 - exp(-turn_speed * get_process_delta_time())
		_direction = _direction.slerp(goal, weight).normalized()
	# The blade of paddle.tscn points along its +Z.
	var to_world := skeleton.global_transform
	var along := (to_world.basis * _direction).normalized()
	var up := Vector3.UP if absf(along.y) < 0.99 else Vector3.RIGHT
	var hand := to_world * upper
	visual.global_transform = Transform3D(Basis.looking_at(along, up, true), hand)
	# The line above drops the scale, and the model is many times too big without.
	visual.scale = Vector3.ONE * held_item.get_grip_scale()
	visual.global_position = hand - along * grip_point * visual.global_basis.get_scale().z
