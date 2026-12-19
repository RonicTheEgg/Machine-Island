class_name ItemPusherComponent extends Node
## Pushes dropped items out of the way of a body that walks into them. Server
## only, from the body's synced position; ItemSync tells the other peers. The
## body (Player or Zombie) needs an entity_spawner.

const _INTERVAL: float = 0.1
## An item isn't pushed again this soon, in seconds.
const _REPUSH_TIME: float = 0.4

@export var parent: Node3D
## Items closer than this to the body's feet, sideways, get pushed, in metres.
@export_range(0.1, 5.0, 0.05, "suffix:m") var radius: float = 1.0
## Items up to this high above the feet get pushed, in metres.
@export_range(0.1, 5.0, 0.05, "suffix:m") var reach_up: float = 1.2
## The body has to move at least this fast, in m/s.
@export var min_speed: float = 1.0
## Slowest push, in m/s. Faster bodies push harder.
@export var push_speed: float = 3.0
@export var push_up: float = 1.5

var _last_position: Vector3 = Vector3.INF
var _waited: float = 0.0

func _ready() -> void:
	set_process(false)
	if !parent:
		push_error("item pusher component is missing its parent")
		return
	set_process(!NetworkHandler.using_multiplayer or multiplayer.is_server())

func _process(delta: float) -> void:
	_waited += delta
	if _waited < _INTERVAL:
		return
	var step := parent.global_position - _last_position if _last_position.is_finite() else Vector3.ZERO
	_last_position = parent.global_position
	step.y = 0.0
	var speed := step.length() / _waited
	_waited = 0.0
	# Too slow, or a teleport.
	if speed < min_speed or step.length() > 3.0:
		return
	var spawner := parent.get(&"entity_spawner") as EntitySpawner
	if spawner == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for item: RigidBody3D in spawner.get_world_items():
		if item.collision_layer == 0:
			continue
		var to := item.global_position - parent.global_position
		if to.y < -0.5 or to.y > reach_up:
			continue
		to.y = 0.0
		if to.length() > radius or now - float(item.get_meta(&"pushed_at", -INF)) < _REPUSH_TIME:
			continue
		item.set_meta(&"pushed_at", now)
		var away := to.normalized() if to.length() > 0.05 else step.normalized()
		var direction := (away + step.normalized()).normalized()
		spawner.push_world_item(item, direction * maxf(push_speed, speed) + Vector3.UP * push_up)

static func find_in(node: Node) -> ItemPusherComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ItemPusherComponent:
			return child as ItemPusherComponent
	return null
