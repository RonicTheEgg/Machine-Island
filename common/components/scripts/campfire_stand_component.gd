class_name CampfireStandComponent extends Node
## The stand over a campfire that food hangs from, added after the fire was built.
## The server decides; every peer shows it.

@export var parent: Structure
@export var health: HealthComponent
## What it cost, for what drops when the campfire breaks.
@export var data: BuildData
@export var model: Node3D
@export var shape: CollisionShape3D
@export var build_sound: SoundData

## Every peer. Read only.
var is_built: bool = false

func _ready() -> void:
	if !parent or !health or !data or !model or !shape:
		push_error("campfire stand component is missing a reference")
		return
	model.visible = false
	shape.disabled = true
	if !NetworkHandler.using_multiplayer or multiplayer.is_server():
		health.died.connect(_on_died)
	else:
		_request_state.rpc_id(1)

static func find_in(node: Node) -> CampfireStandComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is CampfireStandComponent:
			return child as CampfireStandComponent
	return null

## Server and singleplayer. False if it stands already.
func build() -> bool:
	if is_built:
		return false
	_show_built(true)
	if NetworkHandler.using_multiplayer:
		_receive_built.rpc(true)
	return true

func _show_built(with_sound: bool) -> void:
	if is_built:
		return
	is_built = true
	model.visible = true
	shape.set_deferred("disabled", false)
	if with_sound:
		OneShotSound.play_at(build_sound, parent, parent.global_position + Vector3.UP)

# Server and singleplayer.
func _on_died() -> void:
	if !is_built or !parent.entity_spawner:
		return
	for cost: ItemCost in data.costs:
		parent.entity_spawner.scatter_item(cost.item, data.get_refund(cost), parent.global_position)

# Server. For a peer that just got this campfire.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server() and is_built:
		_receive_built.rpc_id(multiplayer.get_remote_sender_id(), false)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _receive_built(with_sound: bool) -> void:
	_show_built(with_sound)
