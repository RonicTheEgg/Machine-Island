class_name HarvestEffectsComponent extends Node
## Shows hits on its parent: shakes it, throws chips, and topples it when it is
## cut down, with the sounds that go with it. Every peer; changes no game state.

@export var parent: Node3D
## Shaken on a hit. The collision stays still.
@export var visual: Node3D
## Turned off when the parent falls, so nobody gets stuck in it.
@export var collision: CollisionShape3D
## One-shot CPUParticles3D.
@export var chips_scene: PackedScene
@export var shake_degrees: float = 1.0
@export var shake_time: float = 0.35
## Height of the cut above the parent's origin, before scaling.
@export var cut_height: float = 0.1

@export_group("Sounds")
## Hit with the right tool.
@export var hit_sound: SoundData
## Hit with bare hands or any other tool.
@export var weak_hit_sound: SoundData
@export var cut_sound: SoundData
@export var land_sound: SoundData

var _tween: Tween = null

func _ready() -> void:
	if !parent or !visual or !collision or !chips_scene:
		push_error("harvest effects component is missing a reference")

static func find_in(node: Node) -> HarvestEffectsComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HarvestEffectsComponent:
			return child as HarvestEffectsComponent
	return null

## point is where the hit landed, in world space. strong means the right tool.
func play_hit(point: Vector3, strong: bool) -> void:
	OneShotSound.play_at(hit_sound if strong else weak_hit_sound, parent.get_parent(), point)
	var outwards := point - parent.global_position
	outwards.y = 0.0
	outwards = outwards.normalized() if !outwards.is_zero_approx() else Vector3.FORWARD
	_spawn_chips(point, outwards)

	# Rock away from the hit and back, weaker every time.
	if _tween:
		_tween.kill()
	var axis := (parent.global_basis.orthonormalized().inverse() * Vector3.UP.cross(-outwards)).normalized()
	_tween = create_tween()
	_tween.tween_method(_shake.bind(axis), 0.0, 1.0, shake_time)

## Topples the parent until it points along direction, then removes it.
func play_fall(direction: Vector3, duration: float) -> void:
	collision.set_deferred("disabled", true)
	if _tween:
		_tween.kill()
	visual.basis = Basis.IDENTITY
	var start := parent.global_transform
	OneShotSound.play_at(cut_sound, parent.get_parent(), start.origin + Vector3.UP)
	var pivot := start.origin + Vector3.UP * cut_height * start.basis.get_scale().y
	var turn := Quaternion(Vector3.UP, direction.normalized())
	_tween = create_tween()
	# Slow at first, then it speeds up and bounces a little on the ground.
	_tween.tween_method(_fall.bind(start, pivot, turn), 0.0, 1.0, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_play_land.bind(start.origin + direction * 0.5))
	_tween.tween_method(_fall.bind(start, pivot, turn), 1.0, 0.97, 0.12).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_fall.bind(start, pivot, turn), 0.97, 1.0, 0.14).set_ease(Tween.EASE_IN)
	_tween.tween_interval(0.6)
	_tween.tween_property(parent, "scale", Vector3.ONE * 0.01, 0.3).set_ease(Tween.EASE_IN)
	_tween.tween_callback(parent.queue_free)

func _shake(progress: float, axis: Vector3) -> void:
	var angle := sin(progress * TAU * 2.0) * (1.0 - progress) * deg_to_rad(shake_degrees)
	visual.basis = Basis(axis, angle)

func _fall(progress: float, start: Transform3D, pivot: Vector3, turn: Quaternion) -> void:
	var rotated := Basis(Quaternion.IDENTITY.slerp(turn, progress))
	parent.global_transform = Transform3D(rotated * start.basis, pivot + rotated * (start.origin - pivot))

func _play_land(at: Vector3) -> void:
	OneShotSound.play_at(land_sound, parent.get_parent(), at)

# Added next to the parent, so the chips outlive a tree that falls or streams out.
func _spawn_chips(point: Vector3, outwards: Vector3) -> void:
	var chips := chips_scene.instantiate() as CPUParticles3D
	if !chips:
		return
	parent.get_parent().add_child(chips)
	chips.global_position = point
	chips.direction = (outwards + Vector3.UP * 0.6).normalized()
	chips.finished.connect(chips.queue_free)
	chips.emitting = true
