class_name ZombieBrainComponent extends Node
## Decides what a zombie does: climb out of the ground, shamble around, pick up
## tools, chase and attack players, and burrow back after sunrise once it chases
## nobody. Server: decides. Every peer: hears every change of state, for the
## animations and sounds.

## Every peer. elapsed is how long the state has already lasted, for a peer that
## joins in the middle of it.
signal state_changed(state: State, elapsed: float)

enum State {
	## Climbing out of the ground.
	EMERGING,
	WANDER,
	## Spotted someone and shrieks before the chase.
	ALERT,
	CHASE,
	ATTACK,
	## Shaken by a parry.
	STAGGER,
	## Going back into the ground. It is removed at the end.
	BURROW,
	DEAD,
}

## Shrieks again only for a target it hasn't had for this long, in seconds.
const _ALERT_COOLDOWN: float = 20.0
## How often it looks for tools on the ground, in seconds.
const _TOOL_LOOK_INTERVAL: float = 1.0

@export var parent: Zombie
@export var health: HealthComponent
@export var senses: SensesComponent
@export var walker: WalkerComponent
@export var swim: ZombieSwimComponent
@export var attack: EnemyAttackComponent
@export var weapon: WeaponHolderComponent
## Says how long the emerging, shrieking and burrowing take.
@export var animation: ZombieAnimationComponent
## How far it shambles from where it stands, in metres.
@export_range(0.0, 50.0, 0.5, "suffix:m") var wander_radius: float = 10.0
## Shortest and longest pause between two shambles, in seconds.
@export var wander_pause: Vector2 = Vector2(3.0, 8.0)
## Longest wait after sunrise before it burrows, if it chases nobody.
@export_range(0.0, 600.0, 1.0, "suffix:s") var burrow_delay: float = 60.0
## How long the body lies there after death.
@export_range(0.0, 120.0, 1.0, "suffix:s") var corpse_time: float = 8.0

## Every peer. Read only.
var state: State = State.EMERGING

# Server.
var _state_started: float = 0.0
var _state_left: float = 0.0
var _burrow_at: float = INF
var _last_alert: float = -INF
var _pause_left: float = 0.0
var _tool_look_left: float = 0.0
var _wanted_tool: RigidBody3D = null
var _investigate: Vector3 = Vector3.INF
var _clock: DayNightComponent = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	set_physics_process(false)
	if !parent or !parent.data or !health or !senses or !walker or !swim or !attack or !weapon or !animation:
		push_error("zombie brain component is missing a reference")
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_state.rpc_id(1)
		return
	_rng.seed = parent.spawn_seed + 1
	walker.turn_speed = parent.data.turn_speed
	health.died.connect(_on_died)
	senses.target_changed.connect(_on_target_changed)
	senses.heard.connect(_on_heard)
	attack.parried.connect(_on_parried)
	# Every peer starts in EMERGING, so this is not sent.
	_state_started = _now()
	_state_left = animation.get_duration(State.EMERGING)
	set_physics_process(true)

# Server.
func _physics_process(delta: float) -> void:
	_watch_clock()
	# Goes into deep water only after someone, and swims out of it when it has lost them.
	walker.can_swim = state in [State.CHASE, State.ATTACK]
	match state:
		State.DEAD, State.BURROW:
			_state_left -= delta
			if _state_left <= 0.0:
				set_physics_process(false)
				parent.queue_free()
		State.EMERGING, State.ALERT, State.STAGGER:
			walker.stop(senses.target.global_position if senses.target else Vector3.INF)
			_state_left -= delta
			if _state_left > 0.0:
				return
			# Someone it noticed while climbing out gets the shriek too.
			if state == State.EMERGING and senses.target:
				_go_after_target()
			else:
				_set_state(State.CHASE if senses.target else State.WANDER)
		State.ATTACK:
			walker.stop(senses.target.global_position if senses.target else Vector3.INF)
			if !attack.is_busy():
				_set_state(State.CHASE if senses.target else State.WANDER)
		State.CHASE:
			_chase()
		State.WANDER:
			_wander(delta)

static func find_in(node: Node) -> ZombieBrainComponent:
	return ComponentFinder.find(node, ZombieBrainComponent) as ZombieBrainComponent

## Server. Burrows as soon as it chases nobody, for a level that is unloading or a test.
func burrow_soon() -> void:
	_burrow_at = _now()

func _chase() -> void:
	var target := senses.target
	if target == null:
		_set_state(State.WANDER)
		return
	if attack.is_in_reach(target):
		walker.stop(target.global_position)
		if attack.can_attack():
			_set_state(State.ATTACK)
			attack.start(target)
		return
	walker.move_to(target.global_position, parent.data.run_speed)

func _wander(delta: float) -> void:
	if parent.is_swimming:
		walker.move_to(swim.get_shore_point(), parent.data.walk_speed)
		return
	if _now() >= _burrow_at:
		_start_burrow()
		return
	if _go_for_tool(delta):
		return
	var speed := parent.data.walk_speed
	if _investigate.is_finite():
		walker.move_to(_investigate, speed)
		if walker.has_arrived() or walker.is_blocked:
			_investigate = Vector3.INF
		return
	if !walker.has_arrived() and !walker.is_blocked:
		return
	walker.stop()
	_pause_left -= delta
	if _pause_left > 0.0:
		return
	_pause_left = _rng.randf_range(wander_pause.x, wander_pause.y)
	var offset := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(wander_radius * 0.3, wander_radius)
	walker.move_to(parent.global_position + Vector3(offset.x, 0.0, offset.y), speed)

# Walks to a tool lying near and picks it up. True while it is busy with one.
func _go_for_tool(delta: float) -> bool:
	if weapon.item:
		return false
	_tool_look_left -= delta
	if _tool_look_left <= 0.0:
		_tool_look_left = _TOOL_LOOK_INTERVAL
		_wanted_tool = weapon.find_tool(parent.data.pickup_range)
	if !is_instance_valid(_wanted_tool) or _wanted_tool.collision_layer == 0:
		_wanted_tool = null
		return false
	if weapon.take(_wanted_tool):
		_wanted_tool = null
		walker.stop()
		return false
	walker.move_to(_wanted_tool.global_position, parent.data.walk_speed)
	if walker.is_blocked:
		_wanted_tool = null
	return true

func _start_burrow() -> void:
	walker.stop()
	attack.cancel()
	senses.forget()
	weapon.drop()
	_set_state(State.BURROW)
	_state_left = animation.get_duration(State.BURROW)

# Finds the level's clock once, and plans when to burrow at every sunrise.
func _watch_clock() -> void:
	if is_instance_valid(_clock):
		return
	_clock = DayNightComponent.find_for(self)
	if _clock == null:
		return
	_clock.phase_changed.connect(_on_phase_changed)
	_on_phase_changed(_clock.get_day(), _clock.is_night())

func _on_phase_changed(_day: int, is_night: bool) -> void:
	_burrow_at = INF if is_night else _now() + _rng.randf_range(0.0, burrow_delay)

func _on_target_changed(target: Player) -> void:
	if state in [State.DEAD, State.BURROW, State.EMERGING, State.ALERT, State.STAGGER]:
		return
	if target == null:
		if state in [State.CHASE, State.ATTACK]:
			_investigate = senses.last_known_position
			attack.cancel()
			_set_state(State.WANDER)
		return
	if state == State.WANDER:
		_go_after_target()

# Shrieks before the chase, unless it did a short while ago.
func _go_after_target() -> void:
	_wanted_tool = null
	if _now() - _last_alert > _ALERT_COOLDOWN:
		_last_alert = _now()
		_set_state(State.ALERT)
		_state_left = animation.get_duration(State.ALERT)
	else:
		_set_state(State.CHASE)

func _on_heard(at: Vector3) -> void:
	if state == State.WANDER and senses.target == null:
		_investigate = at

func _on_parried() -> void:
	if state == State.ATTACK:
		_set_state(State.STAGGER)
		_state_left = parent.data.stagger_time

# HealthComponent.died fires once, until the health is restored.
func _on_died() -> void:
	walker.stop()
	attack.cancel()
	senses.forget()
	weapon.drop()
	_set_state(State.DEAD)
	_state_left = corpse_time

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

# Server.
func _set_state(new_state: State) -> void:
	_state_started = _now()
	_show_state(new_state, 0.0)
	if NetworkHandler.using_multiplayer:
		_receive_state.rpc(new_state, 0.0)

# Every peer. A dead or burrowing body is no obstacle and can't be hit.
func _show_state(new_state: State, elapsed: float) -> void:
	state = new_state
	parent.is_dead = state == State.DEAD
	if state == State.DEAD or state == State.BURROW:
		parent.collision_layer = 0
	state_changed.emit(state, elapsed)

# Clients. The whole state, so the next change fixes a lost packet.
@rpc("authority", "call_remote", "reliable")
func _receive_state(new_state: State, elapsed: float) -> void:
	_show_state(new_state, elapsed)

# Server. For a peer that just got this zombie.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		_receive_state.rpc_id(multiplayer.get_remote_sender_id(), state, _now() - _state_started)
