class_name WeaponHolderComponent extends Node
## Lets an enemy pick up a tool from the ground, hold it and drop it again.
## Server: takes and drops the item through the EntitySpawner. Every peer: shows
## the item in the hand.

@export var parent: Zombie
## Where the item is held: a BoneAttachment3D on the right hand.
@export var hand: Node3D
## Tools this close can be taken, from the feet, in metres.
@export_range(0.0, 10.0, 0.1, "suffix:m") var take_reach: float = 2.0
@export var throw_speed: float = 2.0
@export var throw_up: float = 3.0
## Where a dropped item comes out, above the feet.
@export var drop_height: float = 1.4

## Every peer. null with empty hands.
var item: ItemData = null
## Server. Durability of the held item, -1 for a new one.
var durability: int = -1

var _visual: Node3D = null

func _ready() -> void:
	if !parent or !hand:
		push_error("weapon holder component is missing a reference")
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_state.rpc_id(1)

static func find_in(node: Node) -> WeaponHolderComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is WeaponHolderComponent:
			return child as WeaponHolderComponent
	return null

## Every peer. Whether an enemy can use this item as a weapon: tools, not hands.
static func can_hold(data: ItemData) -> bool:
	return data != null and data.tool_data != null and data.tool_data.tool_type != ToolData.ToolType.HAND and !data.world_scene_path.is_empty()

## Every peer. The held tool, or null with empty hands.
func get_tool() -> ToolData:
	return item.tool_data if item else null

## Server. The nearest tool lying within distance, or null.
func find_tool(distance: float) -> RigidBody3D:
	if item or !parent.entity_spawner:
		return null
	var best: RigidBody3D = null
	var best_distance := distance
	for body: RigidBody3D in parent.entity_spawner.get_world_items():
		# Items gliding into another one are already gone.
		if body.collision_layer == 0:
			continue
		var body_distance := body.global_position.distance_to(parent.global_position)
		if body_distance > best_distance:
			continue
		var interaction := InteractionComponent.find_in(body)
		if interaction and can_hold(interaction.item_data):
			best = body
			best_distance = body_distance
	return best

## Server. Takes one tool off the ground if it is in reach. Returns true if it did.
func take(body: RigidBody3D) -> bool:
	if item or !is_instance_valid(body) or !parent.entity_spawner:
		return false
	if body.global_position.distance_to(parent.global_position) > take_reach:
		return false
	var interaction := InteractionComponent.find_in(body)
	if !interaction or !can_hold(interaction.item_data):
		return false
	var data := interaction.item_data
	var taken_durability := interaction.durability
	if interaction.quantity > 1:
		interaction.quantity -= 1
	else:
		parent.entity_spawner.remove_world_item(body)
	_set_item(data, taken_durability)
	return true

## Server. Throws the held item to the ground.
func drop() -> void:
	if !item or !parent.entity_spawner:
		return
	var data := item
	var dropped_durability := durability
	_set_item(null, -1)
	var direction := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var velocity := direction * throw_speed + Vector3.UP * throw_up
	parent.entity_spawner.spawn_dropped_item(data.world_scene_path, parent.global_position + Vector3.UP * drop_height, velocity, 1, dropped_durability)

# Server.
func _set_item(data: ItemData, new_durability: int) -> void:
	durability = new_durability
	_show(data)
	if NetworkHandler.using_multiplayer:
		_receive_item.rpc(data.resource_path if data else "")

# Every peer. Placed like a player holds it (ItemData.held_*), on the same skeleton.
func _show(data: ItemData) -> void:
	item = data
	if is_instance_valid(_visual):
		_visual.queue_free()
	_visual = null
	if !data or !data.held_scene:
		return
	_visual = data.held_scene.instantiate() as Node3D
	_visual.position = data.held_position
	_visual.rotation_degrees = data.held_rotation
	_visual.scale = Vector3.ONE * data.held_scale
	hand.add_child(_visual)

# Clients. The item itself, so a lost packet is fixed by the next one.
@rpc("authority", "call_remote", "reliable")
func _receive_item(path: String) -> void:
	_show(load(path) as ItemData if !path.is_empty() else null)

# Server. For a peer that just got this enemy.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server() and item:
		_receive_item.rpc_id(multiplayer.get_remote_sender_id(), item.resource_path)
