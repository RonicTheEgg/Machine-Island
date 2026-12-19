class_name SensesComponent extends Node
## Finds the player an enemy goes after: one it can see in front of it, one right
## next to it, or one it heard. Knocked and dead players are ignored. Server only;
## the rest of the enemy reads target.

## Server. null when it lost its target.
signal target_changed(target: Player)
## Server. A noise it heard, also while it has a target.
signal heard(at: Vector3)

const GROUP: StringName = &"senses"
const _SCAN_INTERVAL: float = 0.3

@export var parent: Zombie
## Height of the eyes above the feet.
@export var eye_height: float = 2.6
## Where it looks on a player, above the feet.
@export var look_height: float = 1.6
## What blocks the view.
@export_flags_3d_physics var sight_mask: int = 1

## Server. Read only.
var target: Player = null
## Server. Where the target was last seen or heard.
var last_known_position: Vector3 = Vector3.INF

var _since_noticed: float = 0.0
var _scan_left: float = 0.0

func _ready() -> void:
	set_physics_process(false)
	if !parent or !parent.data:
		push_error("senses component is missing a reference")
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return
	add_to_group(GROUP)
	set_physics_process(true)

# Physics, because it casts rays.
func _physics_process(delta: float) -> void:
	if parent.is_dead:
		if target:
			_set_target(null)
		set_physics_process(false)
		return
	_since_noticed += delta
	if target and !_is_valid(target):
		_set_target(null)
	_scan_left -= delta
	if _scan_left > 0.0:
		return
	_scan_left = _SCAN_INTERVAL
	var seen := _find_visible()
	if seen:
		_notice(seen, seen.global_position)
	elif target and _since_noticed > parent.data.forget_time:
		_set_target(null)

static func find_in(node: Node) -> SensesComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is SensesComponent:
			return child as SensesComponent
	return null

## Server. Tells every enemy within radius of at about a noise a player made.
static func make_noise(source: Player, at: Vector3, radius: float) -> void:
	if source == null or !source.is_inside_tree():
		return
	for node: Node in source.get_tree().get_nodes_in_group(GROUP):
		(node as SensesComponent)._hear(source, at, radius)

## Server. Draws every enemy within radius to a place, without showing it a player.
## Those closer than keep_away are there already.
static func lure(from: Node3D, radius: float, keep_away: float) -> void:
	for node: Node in from.get_tree().get_nodes_in_group(GROUP):
		(node as SensesComponent)._notice_lure(from.global_position, radius, keep_away)

## Server. Stops going after the target.
func forget() -> void:
	if target:
		_set_target(null)

# Keeps the target while it can see it, otherwise the nearest one it can see.
func _find_visible() -> Player:
	if target and _can_see(target):
		return target
	var best: Player = null
	var best_distance := INF
	for node: Node in parent.get_parent().get_children():
		var player := node as Player
		if player == null or !_is_valid(player):
			continue
		var distance := parent.global_position.distance_to(player.global_position)
		if distance < best_distance and _can_see(player):
			best = player
			best_distance = distance
	return best

func _can_see(player: Player) -> bool:
	var data := parent.data
	var to := player.global_position - parent.global_position
	var distance := to.length()
	if distance > data.sight_range:
		return false
	if distance > data.feel_range:
		var flat := Vector3(to.x, 0.0, to.z)
		var forward := parent.global_basis.z
		forward.y = 0.0
		if !flat.is_zero_approx() and forward.angle_to(flat) > deg_to_rad(data.sight_angle):
			return false
	var eyes := parent.global_position + Vector3.UP * eye_height
	var exclude: Array[RID] = [parent.get_rid()]
	var query := PhysicsRayQueryParameters3D.create(eyes, player.global_position + Vector3.UP * look_height, sight_mask, exclude)
	var hit := parent.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == player

func _is_valid(player: Player) -> bool:
	return is_instance_valid(player) and player.is_inside_tree() and !player.is_dead and !player.is_knocked

func _hear(source: Player, at: Vector3, radius: float) -> void:
	if parent.is_dead or !_is_valid(source):
		return
	if parent.global_position.distance_to(at) > radius * parent.data.hearing:
		return
	heard.emit(at)
	if target == null or target == source:
		_notice(source, at)

# Every one picks its own spot on its side of the place, so they don't all push
# towards the same point.
func _notice_lure(at: Vector3, radius: float, keep_away: float) -> void:
	var away := parent.global_position - at
	away.y = 0.0
	if parent.is_dead or target or away.length() > radius or away.length() <= keep_away * 1.5:
		return
	heard.emit(at + away.normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8)) * keep_away)

func _notice(player: Player, at: Vector3) -> void:
	_since_noticed = 0.0
	last_known_position = at
	if target != player:
		_set_target(player)

func _set_target(player: Player) -> void:
	target = player
	target_changed.emit(player)
