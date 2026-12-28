class_name MeleeComponent extends Node
## Turns the player's swings into damage on anything with a HealthComponent.
## Owning peer: checks what the swing lands on and reports it.
## Server: checks the report against the swing, the distance and the friendly
## fire rule, lets the target block or parry it, then applies the damage and tells
## every peer to play the hit sound.

@export var parent: Player
@export var tool_component: ToolComponent
@export var raycast: RayCast3D
## The attacker's own, for the stronger hit after a parry.
@export var block: BlockComponent
@export var rules: GameRules
## How far from the camera a swing lands, in metres.
@export var reach: float = 3.5
## When in the swing it lands, as a part of the tool's cooldown.
@export_range(0.0, 1.0, 0.05) var impact_moment: float = 0.45
## Extra distance the server accepts, for lag and the camera offset.
@export var reach_slack: float = 3.0
## Where the hit sound plays, above the feet of whoever is hit, in metres.
@export var hit_height: float = 1.2

# Server. The tool of the last accepted swing, null once it has hit something.
var _swing_tool: ToolData = null
# Last collider looked at and the body it stands for, so find_in() (a recursive
# search) only runs when the raycast hits something new.
var _cached_collider: Object = null
var _cached_target: CollisionObject3D = null
var _cached_health: HealthComponent = null

func _ready() -> void:
	if !parent or !tool_component or !raycast or !block or !rules:
		push_error("melee component is missing a reference")
		return
	tool_component.tool_used.connect(_on_tool_used)
	if parent.is_local:
		tool_component.swing_started.connect(_on_swing_started)

static func find_in(node: Node) -> MeleeComponent:
	return ComponentFinder.find(node, MeleeComponent) as MeleeComponent

## Local player. What a swing would land on now that has health, or null.
func get_target() -> CollisionObject3D:
	var collider := raycast.get_collider()
	if collider == null or raycast.global_position.distance_to(raycast.get_collision_point()) > reach:
		return null
	if collider != _cached_collider:
		_cached_collider = collider
		_cached_target = _find_body(collider)
		_cached_health = HealthComponent.find_in(_cached_target)
	return _cached_target

## Local player. True while the target is able to hit back, for the block prompt:
## knocked players and dead zombies have no health left, and a campfire can't.
func is_facing_fighter() -> bool:
	return get_target() != null and is_instance_valid(_cached_health) and _cached_health.is_creature and _cached_health.health > 0

func _find_body(collider: Object) -> CollisionObject3D:
	# A knocked player's hitbox stands for the player.
	var body := collider as CollisionObject3D
	var player := KnockHitboxComponent.get_player(collider)
	if player:
		body = player
	return body if HealthComponent.find_in(body) else null

# Server and singleplayer.
func _on_tool_used(tool: ToolData) -> void:
	_swing_tool = tool

# Owning peer. Shows nothing by itself: only the server knows if it hurts.
func _on_swing_started(tool: ToolData) -> void:
	await get_tree().create_timer(tool.use_cooldown * impact_moment, false).timeout
	var body := get_target()
	if !body:
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_hit.rpc_id(1, body.get_path())
	else:
		_hit(body)

# Server and singleplayer. Every accepted swing can hit once.
func _hit(body: CollisionObject3D) -> void:
	if !_swing_tool or !body or body == parent:
		return
	if body is Player and !rules.friendly_fire:
		return
	var limit := reach + reach_slack
	# The middle of a raft is far from its edge.
	if body is Structure:
		limit += (body as Structure).data.hull.length()
	if parent.global_position.distance_to(body.global_position) > limit:
		return
	var health := HealthComponent.find_in(body)
	if !health:
		return
	var tool := _swing_tool
	_swing_tool = null
	var damage := roundi(tool.damage * block.take_counter())
	var target_block := BlockComponent.find_in(body)
	var passed := target_block.receive_hit(damage, parent) if target_block else damage
	var was_stopped := passed < damage
	# A knocked or dead body loses no health, but the hit still lands.
	if health.apply_damage(passed) > 0 or was_stopped:
		tool_component.wear_tool()
	# BlockComponent plays the sound of a stopped hit, StructureBreakComponent the
	# one of a hit on a structure.
	if was_stopped or !health.is_creature:
		return
	var at := body.global_position + Vector3.UP * hit_height
	_show_hit(at)
	if NetworkHandler.using_multiplayer:
		_receive_hit.rpc(at)

# Every peer. The tool is the one in hand here, like the swing itself.
func _show_hit(at: Vector3) -> void:
	OneShotSound.play_at(tool_component.get_tool().hit_sound, parent, at)

# Server. Only the player's owner may report its hits.
@rpc("any_peer", "call_remote", "reliable")
func _request_hit(body_path: NodePath) -> void:
	if !multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() == parent.get_multiplayer_authority():
		_hit(get_node_or_null(body_path) as CollisionObject3D)

# Other peers. Only a sound, so a lost packet skips one. any_peer, because a
# player's nodes belong to its owner and not to the server.
@rpc("any_peer", "call_remote", "unreliable")
func _receive_hit(at: Vector3) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_show_hit(at)
