class_name KnockPoseComponent extends Node
## Plays the knocked body's animations: the fall, lying, crawling, being carried
## and standing up after a revive. Every peer, visual only: it works the crawl
## out from how the body moves, so nothing is synced.

@export var parent: Player
@export var knock: KnockComponent
@export var held_item: HeldItemComponent
@export var animation_tree: AnimationTree
@export var animation_player: AnimationPlayer
## The model, which moves smoothly on remote peers too.
@export var visual: Node3D
@export var fall_animation: StringName = &"fall/fall"
@export var lying_animation: StringName = &"fall/lying"
@export var crawl_animation: StringName = &"crawling/crawl"
@export var carried_animation: StringName = &"being_carried/carried"
@export var stand_up_animation: StringName = &"stand_up/stand_up"
@export var fall_speed: float = 1.5
## Crawling speed in m/s at which the crawl animation plays at normal speed.
@export var crawl_animation_speed: float = 1.0
## Horizontal speed above which the body counts as crawling.
@export var moving_threshold: float = 0.3
## Blend between poses, in seconds. Lying to crawling rolls the body over.
@export var blend_time: float = 0.35

# Speed is measured over this window, because the synced position only moves
# 20 times a second and the body only on physics frames.
const _WINDOW: float = 0.2

var _current: StringName = &""
var _fall_left: float = 0.0
var _window_time: float = 0.0
var _window_distance: float = 0.0
var _speed: float = 0.0
var _last_position: Vector3 = Vector3.ZERO

func _ready() -> void:
	set_process(false)
	if !parent or !knock or !held_item or !animation_tree or !animation_player or !visual:
		push_error("knock pose component is missing a reference")
		return
	knock.state_changed.connect(_on_state_changed)
	knock.carrier_changed.connect(_on_carrier_changed)

func _process(delta: float) -> void:
	if parent.is_dead:
		# The death keeps the body as it lies.
		set_process(false)
		return
	_measure_speed(delta)
	if knock.state != KnockComponent.State.DOWN:
		return
	if knock.carrier != null:
		_play(carried_animation)
		return
	_fall_left -= delta
	if _fall_left > 0.0:
		return
	if _speed > moving_threshold:
		_play(crawl_animation, clampf(_speed / crawl_animation_speed, 0.5, 2.0))
	else:
		_play(lying_animation)

static func find_in(node: Node) -> KnockPoseComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is KnockPoseComponent:
			return child as KnockPoseComponent
	return null

func _on_state_changed(state: KnockComponent.State) -> void:
	match state:
		KnockComponent.State.DOWN:
			_go_down()
		KnockComponent.State.GETTING_UP:
			var animation := animation_player.get_animation(stand_up_animation)
			_play(stand_up_animation, animation.length / maxf(knock.get_up_time, 0.1))
		KnockComponent.State.UP:
			_stand()

func _on_carrier_changed(carrier: Player) -> void:
	if carrier != null or knock.state != KnockComponent.State.DOWN:
		return
	# Put down: lie still until the body moves again. At once, because a death
	# that follows stops this component.
	_fall_left = 0.0
	_play(lying_animation)

func _go_down() -> void:
	if parent.is_dead:
		return
	held_item.update_hand()
	# The tree blends the living poses and would overwrite these.
	animation_tree.active = false
	_current = &""
	_play(fall_animation, fall_speed)
	_fall_left = animation_player.get_animation(fall_animation).length / fall_speed
	_last_position = visual.global_position
	_speed = 0.0
	set_process(true)

func _stand() -> void:
	set_process(false)
	_current = &""
	if parent.is_dead:
		return
	held_item.update_hand()
	animation_player.speed_scale = 1.0
	animation_player.stop()
	animation_tree.active = true

func _play(animation: StringName, speed: float = 1.0) -> void:
	if animation == _current:
		animation_player.speed_scale = speed
		return
	_current = animation
	animation_player.speed_scale = speed
	animation_player.play(animation, blend_time)

func _measure_speed(delta: float) -> void:
	var position := visual.global_position
	var moved := position - _last_position
	_last_position = position
	_window_time += delta
	# A jump this big is a put-down or a teleport, not crawling.
	if moved.length() < 2.0:
		_window_distance += Vector2(moved.x, moved.z).length()
	if _window_time >= _WINDOW:
		_speed = _window_distance / _window_time
		_window_time = 0.0
		_window_distance = 0.0
