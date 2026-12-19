class_name ZombieAnimationComponent extends Node
## Plays a zombie's animations from its state, its movement and its attacks.
## Every peer by itself; the movement comes from the synced position, so nothing
## more is sent. Each zombie picks its own idle, walk, run and death from its seed.
## A hit plays a short flinch, unless a clip that matters (an attack, the scream)
## is playing.

## How fast the measured speed follows the real one. Higher is faster.
const _SPEED_FOLLOW: float = 5.0
## Below this speed it stands, in m/s.
const _STAND_SPEED: float = 0.35

@export var parent: Zombie
@export var brain: ZombieBrainComponent
@export var attack: EnemyAttackComponent
@export var variation: BodyVariationComponent
@export var health: HealthComponent
@export var animation_player: AnimationPlayer
## The visual model, which moves smoothly on every peer.
@export var visual: Node3D

@export_group("Clips")
@export var idle_animations: Array[StringName] = []
@export var walk_animations: Array[StringName] = []
@export var run_animations: Array[StringName] = []
@export var death_animations: Array[StringName] = []
## Played forwards to come out of the ground and backwards to go back in.
@export var emerge_animation: StringName = &""
@export var alert_animation: StringName = &""
## One is picked at random for each hit.
@export var hit_animations: Array[StringName] = []
## Swimming and treading water. The player's clips, on the same skeleton.
@export var swim_animation: StringName = &""
@export var float_animation: StringName = &""

@export_group("Speeds")
## Speed at which the walk clips look right, at a body scale of 1, in m/s.
@export var walk_clip_speed: float = 1.6
## Same for the run clips.
@export var run_clip_speed: float = 6.0
@export_range(0.25, 4.0, 0.05) var emerge_speed: float = 1.5
@export_range(0.25, 4.0, 0.05) var alert_speed: float = 1.3
@export_range(0.0, 1.0, 0.05, "suffix:s") var blend_time: float = 0.25
## Speed at which the swim clip looks right, in m/s.
@export var swim_clip_speed: float = 2.0
@export_range(0.25, 4.0, 0.05) var hit_speed: float = 1.3
## The legs take over again after this long, so a running zombie doesn't slide
## through the whole clip.
@export_range(0.1, 3.0, 0.05, "suffix:s") var hit_time: float = 0.6

var _idle: StringName = &""
var _walk: StringName = &""
var _run: StringName = &""
var _death: StringName = &""
var _speed: float = 0.0
var _last_position: Vector3 = Vector3.INF
# A clip that plays to its end before the legs take over again.
var _is_one_shot: bool = false
# Seconds left of a flinch, which ends early. 0 when none plays.
var _hit_left: float = 0.0

func _ready() -> void:
	if !parent or !brain or !attack or !variation or !health or !animation_player or !visual:
		push_error("zombie animation component is missing a reference")
		set_process(false)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = parent.spawn_seed + 2
	_idle = _pick(idle_animations, rng)
	_walk = _pick(walk_animations, rng)
	_run = _pick(run_animations, rng)
	_death = _pick(death_animations, rng)
	brain.state_changed.connect(_on_state_changed)
	attack.move_started.connect(_on_move_started)
	animation_player.animation_finished.connect(_on_animation_finished)
	health.damaged.connect(_on_damaged)
	_on_state_changed(brain.state, 0.0)

func _process(delta: float) -> void:
	var moved := visual.global_position - _last_position if _last_position.is_finite() else Vector3.ZERO
	_last_position = visual.global_position
	moved.y = 0.0
	if delta > 0.0 and moved.length() < 5.0:
		_speed = lerpf(_speed, moved.length() / delta, 1.0 - exp(-_SPEED_FOLLOW * delta))
	if _hit_left > 0.0:
		_hit_left -= delta
		if _hit_left <= 0.0:
			_is_one_shot = false
	if _is_one_shot or brain.state in [ZombieBrainComponent.State.DEAD, ZombieBrainComponent.State.BURROW]:
		return
	var body_scale := variation.body_scale
	if parent.is_swimming:
		if _speed < _STAND_SPEED:
			_play_loop(float_animation, 1.0)
		else:
			_play_loop(swim_animation, _speed / swim_clip_speed)
	elif _speed < _STAND_SPEED:
		_play_loop(_idle, 1.0)
	elif _speed < (walk_clip_speed + run_clip_speed) * 0.5 * body_scale:
		_play_loop(_walk, _speed / (walk_clip_speed * body_scale))
	else:
		_play_loop(_run, _speed / (run_clip_speed * body_scale))

static func find_in(node: Node) -> ZombieAnimationComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ZombieAnimationComponent:
			return child as ZombieAnimationComponent
	return null

## Every peer. How long a state that plays a whole clip takes, in seconds.
func get_duration(state: ZombieBrainComponent.State) -> float:
	match state:
		ZombieBrainComponent.State.EMERGING, ZombieBrainComponent.State.BURROW:
			return _get_length(emerge_animation) / emerge_speed
		ZombieBrainComponent.State.ALERT:
			return _get_length(alert_animation) / alert_speed
	return 0.0

func _on_state_changed(state: ZombieBrainComponent.State, elapsed: float) -> void:
	_hit_left = 0.0
	match state:
		ZombieBrainComponent.State.EMERGING:
			_play_once(emerge_animation, emerge_speed, elapsed, 0.0)
		ZombieBrainComponent.State.ALERT:
			_play_once(alert_animation, alert_speed, elapsed, blend_time)
		ZombieBrainComponent.State.BURROW:
			_play_once(emerge_animation, -emerge_speed, elapsed, blend_time)
		ZombieBrainComponent.State.DEAD:
			_play_once(_death, 1.0, elapsed, blend_time)
		ZombieBrainComponent.State.STAGGER:
			_is_one_shot = false
			_play_loop(_idle, 1.0)
		ZombieBrainComponent.State.WANDER, ZombieBrainComponent.State.CHASE:
			_is_one_shot = false

func _on_move_started(move: MeleeMove, speed_scale: float) -> void:
	_hit_left = 0.0
	if !parent.is_dead:
		_play_once(move.animation, move.speed * speed_scale, 0.0, blend_time)

func _on_damaged(_amount: int, kind: HealthComponent.DamageKind) -> void:
	if kind != HealthComponent.DamageKind.HIT or parent.is_dead or health.health <= 0:
		return
	# A flinch may cut another flinch short, but not an attack or the scream.
	if _is_one_shot and _hit_left <= 0.0:
		return
	if brain.state not in [ZombieBrainComponent.State.WANDER, ZombieBrainComponent.State.CHASE, ZombieBrainComponent.State.STAGGER]:
		return
	var animation: StringName = hit_animations.pick_random() if !hit_animations.is_empty() else &""
	if animation_player.has_animation(animation):
		_play_once(animation, hit_speed, 0.0, 0.1)
		_hit_left = hit_time

func _on_animation_finished(_name: StringName) -> void:
	# The death clip holds its last frame.
	if !parent.is_dead:
		_is_one_shot = false

# A negative speed plays the clip backwards, from its end.
func _play_once(animation: StringName, speed: float, elapsed: float, blend: float) -> void:
	if !animation_player.has_animation(animation):
		return
	_is_one_shot = true
	animation_player.speed_scale = 1.0
	animation_player.play(animation, blend, speed, speed < 0.0)
	if elapsed > 0.0:
		var length := _get_length(animation)
		var at := elapsed * absf(speed)
		animation_player.seek(clampf(length - at if speed < 0.0 else at, 0.0, length), true)

func _play_loop(animation: StringName, speed: float) -> void:
	if animation.is_empty():
		return
	animation_player.speed_scale = clampf(speed, 0.5, 2.0)
	if animation_player.current_animation != animation:
		animation_player.play(animation, blend_time)

func _get_length(animation: StringName) -> float:
	if animation_player and animation_player.has_animation(animation):
		return animation_player.get_animation(animation).length
	return 2.0

func _pick(options: Array[StringName], rng: RandomNumberGenerator) -> StringName:
	return options[rng.randi() % options.size()] if !options.is_empty() else &""
