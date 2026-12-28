class_name HarvestEffectsComponent extends Node
## Shows hits on its parent: shakes it, throws chips, and topples or bursts it in
## the end, with the sounds that go with it. Every peer; changes no game state.

@export var parent: Node3D
## Shaken on a hit. The collision stays still.
@export var visual: Node3D
## Turned off when the parent falls, so nobody gets stuck in it.
@export var collision: CollisionShape3D
## One-shot CPUParticles3D.
@export var chips_scene: PackedScene
@export var shake_degrees: float = 1.0
@export var shake_time: float = 0.35
## Off: a hit without the right tool only makes a sound.
@export var react_to_weak_hits: bool = true
## One-shot CPUParticles3D for play_break(). Only needed by things that burst.
@export var burst_scene: PackedScene
## Height of the cut above the parent's origin, before scaling.
@export var cut_height: float = 0.1

@export_group("Sounds")
## Hit with the right tool.
@export var hit_sound: SoundData
## Hit with bare hands, or with a wrong tool if wrong_tool_sound is empty.
@export var weak_hit_sound: SoundData
## Hit with a tool that is not the right one.
@export var wrong_tool_sound: SoundData
## Played with every hit too, strong or weak (leaves rustling).
@export var extra_hit_sound: SoundData
## The final hit: when it bursts, or when it starts to fall.
@export var cut_sound: SoundData
## When a falling parent hits the ground.
@export var land_sound: SoundData
## One sound for the whole fall. It starts early enough that its impact lines up
## with the landing.
@export var fall_sound: SoundData
## Where the impact is in fall_sound, in seconds from its start.
@export var fall_impact_time: float = 0.0

var _tween: Tween = null

func _ready() -> void:
	if !parent or !visual or !collision or !chips_scene:
		push_error("harvest effects component is missing a reference")

static func find_in(node: Node) -> HarvestEffectsComponent:
	return ComponentFinder.find(node, HarvestEffectsComponent) as HarvestEffectsComponent

## point is where the hit landed, in world space.
func play_hit(point: Vector3, kind: HarvestData.HitKind) -> void:
	OneShotSound.play_at(_get_hit_sound(kind), parent.get_parent(), point)
	OneShotSound.play_at(extra_hit_sound, parent.get_parent(), point)
	if kind != HarvestData.HitKind.BEST_TOOL and !react_to_weak_hits:
		return
	var outwards := point - parent.global_position
	outwards.y = 0.0
	outwards = outwards.normalized() if !outwards.is_zero_approx() else Vector3.FORWARD
	_spawn_particles(chips_scene, point, outwards)

	# Rock away from the hit and back, weaker every time.
	if _tween:
		_tween.kill()
	var axis := (parent.global_basis.orthonormalized().inverse() * Vector3.UP.cross(-outwards)).normalized()
	_tween = create_tween()
	_tween.tween_method(_shake.bind(axis), 0.0, 1.0, shake_time)

## Bursts the parent into pieces and removes it.
func play_break() -> void:
	collision.set_deferred("disabled", true)
	var center := collision.global_position
	OneShotSound.play_at(cut_sound, parent.get_parent(), center)
	_spawn_particles(burst_scene, center, Vector3.ZERO)
	parent.queue_free()

## Topples the parent until it points along direction, then removes it.
func play_fall(direction: Vector3, duration: float) -> void:
	collision.set_deferred("disabled", true)
	if _tween:
		_tween.kill()
	visual.basis = Basis.IDENTITY
	var start := parent.global_transform
	OneShotSound.play_at(cut_sound, parent.get_parent(), start.origin + Vector3.UP)
	_play_fall_sound(start.origin + direction * 0.5, duration)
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

func _get_hit_sound(kind: HarvestData.HitKind) -> SoundData:
	if kind == HarvestData.HitKind.BEST_TOOL:
		return hit_sound
	if kind == HarvestData.HitKind.WRONG_TOOL and wrong_tool_sound:
		return wrong_tool_sound
	return weak_hit_sound

func _shake(progress: float, axis: Vector3) -> void:
	var angle := sin(progress * TAU * 2.0) * (1.0 - progress) * deg_to_rad(shake_degrees)
	visual.basis = Basis(axis, angle)

func _fall(progress: float, start: Transform3D, pivot: Vector3, turn: Quaternion) -> void:
	var rotated := Basis(Quaternion.IDENTITY.slerp(turn, progress))
	parent.global_transform = Transform3D(rotated * start.basis, pivot + rotated * (start.origin - pivot))

func _play_land(at: Vector3) -> void:
	OneShotSound.play_at(land_sound, parent.get_parent(), at)

# The parent is freed after the fall, so the sound goes next to it.
func _play_fall_sound(at: Vector3, duration: float) -> void:
	if !fall_sound:
		return
	var holder := parent.get_parent()
	var wait := duration - fall_impact_time
	if wait > 0.0:
		await get_tree().create_timer(wait, false).timeout
	if is_instance_valid(holder):
		OneShotSound.play_at(fall_sound, holder, at)

# Added next to the parent, so they outlive a parent that is removed.
func _spawn_particles(scene: PackedScene, point: Vector3, outwards: Vector3) -> void:
	var particles := scene.instantiate() as CPUParticles3D if scene else null
	if !particles:
		return
	parent.get_parent().add_child(particles)
	particles.global_position = point
	particles.direction = (outwards + Vector3.UP * 0.6).normalized()
	particles.finished.connect(particles.queue_free)
	particles.emitting = true
