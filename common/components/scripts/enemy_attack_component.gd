class_name EnemyAttackComponent extends Node
## Lets an enemy hit a player with one of its MeleeMoves, through the player's
## block. Server: picks the move, times its hits and deals the damage. Every peer:
## hears which move started and where a hit landed, for animations and sounds.

## Every peer. A move started. speed_scale is below 1 for a slower move, in water.
signal move_started(move: MeleeMove, speed_scale: float)
## Server. The target parried a hit, so the enemy should be shaken.
signal parried

# Highest difference between the feet of both, in metres.
const _MAX_HEIGHT: float = 2.5

@export var parent: Zombie
@export var variation: BodyVariationComponent
@export var weapon: WeaponHolderComponent
## Gives the length of the moves' animations.
@export var animation_player: AnimationPlayer
## Extra distance for a hit to land, for a target that steps back during the move.
@export_range(0.0, 5.0, 0.1, "suffix:m") var reach_slack: float = 0.8
## Extra distance and height it reaches for someone on a raft, over the edge.
@export_range(0.0, 5.0, 0.1, "suffix:m") var raft_reach: float = 1.0
## Where the hit sound plays, above the target's feet.
@export var hit_height: float = 1.4
## The swing sound comes this long before a hit.
@export_range(0.0, 1.0, 0.05, "suffix:s") var swing_lead: float = 0.15

# Server.
var _move: MeleeMove = null
var _target: Player = null
var _hits_left: Array[float] = []
var _elapsed: float = 0.0
var _duration: float = 0.0
var _rest_left: float = 0.0
var _was_parried: bool = false

func _ready() -> void:
	set_physics_process(false)
	if !parent or !parent.data or !variation or !weapon:
		push_error("enemy attack component is missing a reference")
		return
	set_physics_process(_is_server())

func _physics_process(delta: float) -> void:
	_rest_left -= delta
	if _move == null:
		return
	_elapsed += delta
	while _move != null and !_hits_left.is_empty() and _elapsed >= _hits_left[0]:
		_hits_left.pop_front()
		_hit()
	if _move != null and _elapsed >= _duration:
		_end()

static func find_in(node: Node) -> EnemyAttackComponent:
	return ComponentFinder.find(node, EnemyAttackComponent) as EnemyAttackComponent

## Server. True while a move plays.
func is_busy() -> bool:
	return _move != null

## Server. True if a new move can start now.
func can_attack() -> bool:
	return _move == null and _rest_left <= 0.0 and !parent.data.moves.is_empty()

## Server. True if target is close enough to start a move, wherever it faces. slack
## is extra distance.
func is_in_reach(target: Player, slack: float = 0.0) -> bool:
	var extra := raft_reach if target.is_riding else 0.0
	var to := target.global_position - parent.global_position
	if absf(to.y) > _MAX_HEIGHT + extra:
		return false
	return Vector2(to.x, to.z).length() <= parent.data.attack_reach + extra + slack

## Server. Starts a move against target.
func start(target: Player) -> void:
	if !can_attack():
		return
	var index := randi() % parent.data.moves.size()
	var move := parent.data.moves[index]
	_move = move
	_target = target
	_elapsed = 0.0
	_hits_left.clear()
	for time: float in move.hit_times:
		_hits_left.append(time / (move.speed * _get_speed_scale()))
	_hits_left.sort()
	_duration = get_duration(move)
	_show_move(index)
	if NetworkHandler.using_multiplayer:
		_receive_move.rpc(index)

## Server. Stops the move, for a parried or dying enemy.
func cancel() -> void:
	if _move != null:
		_end()

## Every peer. How long a move takes, in seconds.
func get_duration(move: MeleeMove) -> float:
	if animation_player and animation_player.has_animation(move.animation):
		return animation_player.get_animation(move.animation).length / (move.speed * _get_speed_scale())
	var last := 0.0
	for time: float in move.hit_times:
		last = maxf(last, time)
	return last / (move.speed * _get_speed_scale()) + 0.5

# Every peer. Attacks are slower in the water.
func _get_speed_scale() -> float:
	return parent.data.swim_attack_speed if parent.is_swimming else 1.0

func _is_server() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# Server.
func _end() -> void:
	_move = null
	_target = null
	_rest_left = parent.data.attack_rest

# Server. Lands if the target is still in front of it and in reach.
func _hit() -> void:
	# The target may have left the game since the move started. A freed player can't
	# be passed on as a Player.
	if !is_instance_valid(_target) or !_can_reach(_target):
		return
	var target := _target
	var tool := weapon.get_tool()
	var damage := maxi(variation.damage, tool.damage if tool else 0)
	var factor := _move.damage_factor * (parent.data.swim_damage_factor if parent.is_swimming else 1.0)
	damage = maxi(roundi(damage * factor), 1)
	var passed := damage
	var block := BlockComponent.find_in(target)
	if block:
		_was_parried = false
		block.attacker_parried.connect(_on_attacker_parried)
		passed = block.receive_hit(damage, parent)
		block.attacker_parried.disconnect(_on_attacker_parried)
	var health := HealthComponent.find_in(target)
	if health and passed > 0:
		health.apply_damage(passed)
	# BlockComponent plays the sound of a stopped hit.
	if passed == damage:
		var at := target.global_position + Vector3.UP * hit_height
		_show_hit(at)
		if NetworkHandler.using_multiplayer:
			_receive_hit.rpc(at)
	if block and _was_parried:
		_end()
		parried.emit()

func _can_reach(target: Player) -> bool:
	if target.is_dead or target.is_knocked:
		return false
	if !is_in_reach(target, reach_slack):
		return false
	var to := target.global_position - parent.global_position
	to.y = 0.0
	var forward := parent.global_basis.z
	forward.y = 0.0
	return to.is_zero_approx() or forward.angle_to(to) < deg_to_rad(75.0)

func _on_attacker_parried(attacker: Node3D) -> void:
	if attacker == parent:
		_was_parried = true

# Every peer. The swing sounds follow the move's hits.
func _show_move(index: int) -> void:
	var move := parent.data.moves[index]
	move_started.emit(move, _get_speed_scale())
	var tool := weapon.get_tool()
	var sound := tool.swing_sound if tool else parent.data.swing_sound
	for time: float in move.hit_times:
		_play_later(sound, maxf(time / (move.speed * _get_speed_scale()) - swing_lead, 0.0))

func _play_later(sound: SoundData, delay: float) -> void:
	await get_tree().create_timer(delay, false).timeout
	if is_inside_tree() and !parent.is_dead:
		OneShotSound.play_at(sound, parent, parent.global_position + Vector3.UP * hit_height)

# Every peer.
func _show_hit(at: Vector3) -> void:
	var tool := weapon.get_tool()
	OneShotSound.play_at(tool.hit_sound if tool else parent.data.hit_sound, parent, at)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _receive_move(index: int) -> void:
	if index >= 0 and index < parent.data.moves.size():
		_show_move(index)

# Clients. Only a sound, so a lost one skips it.
@rpc("authority", "call_remote", "unreliable")
func _receive_hit(at: Vector3) -> void:
	_show_hit(at)
