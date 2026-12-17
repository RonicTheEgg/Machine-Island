class_name BodyTurnComponent extends Node
## Lets a remote player's head lead and the body catch up when turning on the
## spot. Runs on every peer, but only does anything for players this peer does
## not control. Visual only: the synced rotation is untouched, so nothing here
## needs syncing.

## The synced body. Its yaw is where the player looks.
@export var parent: Node3D
## Draws the model; this component gives it the yaw offset.
@export var smoothing: VisualSmoothingComponent
## Bends the head and chest towards the look direction.
@export var look: LookModifier
## Furthest the body may trail the look direction, in degrees. Keep it below the
## look modifier's max_yaw, or the head stops short.
@export_range(0.0, 90.0, 1.0) var max_angle: float = 50.0
## How fast the body catches up while standing. Higher is faster.
@export var standing_speed: float = 3.0
## Same, while moving or using an item.
@export var moving_speed: float = 15.0
## Horizontal speed in m/s above which the player counts as moving.
@export var moving_threshold: float = 0.5

var _active: bool = false
var _body_yaw: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _face_time_left: float = 0.0

func _ready() -> void:
	if !parent or !smoothing or !look:
		push_error("body turn component is missing a reference")
		set_process(false)
		return
	_active = NetworkHandler.using_multiplayer and !parent.is_multiplayer_authority()
	look.active = _active
	set_process(_active)
	_body_yaw = parent.global_rotation.y
	_last_position = parent.global_position

func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_face_time_left = maxf(_face_time_left - delta, 0.0)
	var look_yaw := parent.global_rotation.y
	# A knocked body turns where it crawls, and the head doesn't lead.
	if parent is Player and (parent as Player).is_knocked:
		_body_yaw = look_yaw
		smoothing.yaw_offset = 0.0
		return
	var fast := _face_time_left > 0.0 or _is_moving(delta)
	var weight := 1.0 - exp(-(moving_speed if fast else standing_speed) * delta)
	_body_yaw = lerp_angle(_body_yaw, look_yaw, weight)
	var limit := deg_to_rad(max_angle)
	var offset := clampf(wrapf(_body_yaw - look_yaw, -PI, PI), -limit, limit)
	_body_yaw = look_yaw + offset
	smoothing.yaw_offset = offset

static func find_in(node: Node) -> BodyTurnComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is BodyTurnComponent:
			return child as BodyTurnComponent
	return null

## Every peer. Squares the body up to the look direction for duration seconds,
## so a swing goes where the player looks.
func face_look(duration: float) -> void:
	_face_time_left = maxf(_face_time_left, duration)

# Uses the smoothed model, because the synced position only moves 20 times a second.
func _is_moving(delta: float) -> bool:
	var position := smoothing.visual.global_position
	var moved := position - _last_position
	_last_position = position
	return Vector2(moved.x, moved.z).length() / delta > moving_threshold
