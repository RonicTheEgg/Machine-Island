class_name HarvestComponent extends Node
## Turns the player's swings into hits on trees and rocks.
## Owning peer: checks what the swing lands on, shows the hit and reports it.
## Server: checks the report against the swing and the distance, then applies it.

@export var parent: Player
@export var tool_component: ToolComponent
@export var raycast: RayCast3D
## How far from the camera a swing lands, in metres.
@export var reach: float = 3.5
## When in the swing it lands, as a part of the tool's cooldown.
@export_range(0.0, 1.0, 0.05) var impact_moment: float = 0.45
## Extra distance the server accepts, for lag, the camera offset and the trunk.
@export var reach_slack: float = 3.0

# Server. The tool of the last accepted swing, null once it has hit something.
var _swing_tool: ToolData = null
var _registry: HarvestRegistryComponent = null
var _cached_collider: Object = null
var _cached_target: HarvestableComponent = null

func _ready() -> void:
	if !parent or !tool_component or !raycast:
		push_error("harvest component is missing a reference")
		return
	tool_component.tool_used.connect(_on_tool_used)
	if !parent.is_local:
		return
	tool_component.swing_started.connect(_on_swing_started)
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_state_when_ready()

static func find_in(node: Node) -> HarvestComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is HarvestComponent:
			return child as HarvestComponent
	return null

## Local player. What a swing would hit now, or null.
func get_target() -> HarvestableComponent:
	var collider := raycast.get_collider()
	if collider == null or raycast.global_position.distance_to(raycast.get_collision_point()) > reach:
		return null
	# find_in() is a recursive search, so only run it for a new collider.
	if collider != _cached_collider or (_cached_target and !is_instance_valid(_cached_target)):
		_cached_collider = collider
		_cached_target = HarvestableComponent.find_in(collider as Node)
	return _cached_target

## Local player. True if the tool in hand is the right one for the target.
func has_best_tool(target: HarvestableComponent) -> bool:
	var registry := _get_registry()
	return registry != null and registry.get_data(target.id).is_best_tool(tool_component.get_tool())

## Local player. False if swinging at the target does nothing with this tool.
func can_damage(target: HarvestableComponent) -> bool:
	var registry := _get_registry()
	return registry != null and registry.get_data(target.id).get_damage(tool_component.get_tool()) > 0

## Local player. What the prompt says about the target.
func get_verb(target: HarvestableComponent) -> String:
	if has_best_tool(target):
		return _get_registry().get_data(target.id).verb
	if !can_damage(target):
		var registry := _get_registry()
		return registry.get_data(target.id).needs_tool_text if registry else ""
	return "Punch" if tool_component.get_tool().tool_type == ToolData.ToolType.HAND else "Hit"

func _get_registry() -> HarvestRegistryComponent:
	if !is_instance_valid(_registry) and parent.level_manager and parent.level_manager.has_level():
		_registry = HarvestRegistryComponent.find_in(parent.level_manager.get_level())
	return _registry

func _request_state_when_ready() -> void:
	if !parent.level_manager:
		return
	if !parent.level_manager.has_level():
		await parent.level_manager.level_loaded
	var registry := _get_registry()
	if registry:
		registry.request_state()

# Server and singleplayer.
func _on_tool_used(tool: ToolData) -> void:
	_swing_tool = tool

# Owning peer.
func _on_swing_started(tool: ToolData) -> void:
	await get_tree().create_timer(tool.use_cooldown * impact_moment, false).timeout
	var target := get_target()
	var registry := _get_registry()
	if !target or !registry:
		return
	var point := raycast.get_collision_point()
	registry.show_hit(target.id, point, registry.get_data(target.id).is_best_tool(tool))
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_hit.rpc_id(1, target.id, point)
	else:
		_hit(target.id, point)

# Server and singleplayer. Every accepted swing can hit once.
func _hit(id: Vector3i, point: Vector3) -> void:
	var registry := _get_registry()
	if !registry or !_swing_tool:
		return
	if registry.get_distance(id, parent.global_position) > reach + reach_slack:
		return
	var tool := _swing_tool
	_swing_tool = null
	var hitter_id := parent.get_multiplayer_authority()
	if registry.apply_hit(id, tool, hitter_id, parent.global_position, point, parent.entity_spawner):
		tool_component.wear_tool()

# Server. Only the player's owner may report its hits.
@rpc("any_peer", "call_remote", "reliable")
func _request_hit(id: Vector3i, point: Vector3) -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != parent.get_multiplayer_authority() or !point.is_finite():
		return
	_hit(id, point)
