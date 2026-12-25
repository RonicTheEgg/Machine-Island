class_name LootComponent extends Node
## Lets the player open loot containers by holding the interact key.
## Owning peer: runs the hold and asks for the container to be opened.
## Server: checks who asks, how far away and how often, then opens it.

@export var parent: Player
@export var raycast: RayCast3D
## The luck for what comes out. Optional.
@export var effects: StatusEffectComponent
## Distance the server accepts, from the player's feet: the raycast's 4 m plus
## some for lag.
@export var server_reach: float = 7.0

## Local player. The container being looked at, or null.
var target: LootableComponent = null
## Local player. How far along opening the target is, 0 to 1.
var progress: float = 0.0

# Only a key press on the container itself starts a hold, so holding the key
# after picking up an item doesn't open what is behind it.
var _is_holding: bool = false
var _cached_collider: Object = null
var _cached_target: LootableComponent = null
var _registry: LootRegistryComponent = null
# Server. When this player opened its last container.
var _last_open_msec: int = -100000

func _ready() -> void:
	if !parent or !raycast:
		push_error("loot component is missing a reference")
		set_process(false)
		return
	set_process(parent.is_local)
	if parent.is_local and NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_state_when_ready()

func _process(delta: float) -> void:
	var looked_at := _find_target()
	if looked_at != target:
		target = looked_at
		_stop_holding()
	if !target or target.is_open or !Input.is_action_pressed("interact"):
		_stop_holding()
		return
	if Input.is_action_just_pressed("interact"):
		_is_holding = true
	if !_is_holding:
		return
	progress += delta / maxf(target.data.open_time, 0.01)
	if progress >= 1.0:
		_stop_holding()
		_request(target.id)

static func find_in(node: Node) -> LootComponent:
	return ComponentFinder.find(node, LootComponent) as LootComponent

func _stop_holding() -> void:
	_is_holding = false
	progress = 0.0

func _find_target() -> LootableComponent:
	if parent.is_inventory_open or !parent.has_free_hands() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return null
	var collider := raycast.get_collider()
	if collider == null:
		return null
	# find_in() is a recursive search, so only run it for a new collider.
	if collider != _cached_collider or (_cached_target and !is_instance_valid(_cached_target)):
		_cached_collider = collider
		_cached_target = LootableComponent.find_in(collider as Node)
	return _cached_target

func _get_registry() -> LootRegistryComponent:
	if !is_instance_valid(_registry) and parent.level_manager:
		_registry = LootRegistryComponent.find_in(parent.level_manager.get_level())
	return _registry

# Owning client. Containers opened before it joined.
func _request_state_when_ready() -> void:
	if parent.level_manager == null:
		return
	if !parent.level_manager.has_level():
		await parent.level_manager.level_loaded
	var registry := _get_registry()
	if registry:
		registry.request_state()

# Owning peer.
func _request(id: int) -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_open.rpc_id(1, id)
	else:
		_open(id)

# Server and singleplayer.
func _open(id: int) -> void:
	var registry := _get_registry()
	if !registry or registry.get_distance(id, parent.global_position) > server_reach:
		return
	# Half the hold time, because lag can bunch requests together.
	var wait_msec := registry.get_data(id).open_time * 500.0
	if Time.get_ticks_msec() - _last_open_msec < wait_msec:
		return
	var luck := effects.get_strength(StatusEffectData.Kind.LUCK) if effects else 0.0
	if registry.open(id, parent.get_multiplayer_authority(), parent.entity_spawner, luck):
		_last_open_msec = Time.get_ticks_msec()

# Server. Only the player's owner may open containers with it.
@rpc("any_peer", "call_remote", "reliable")
func _request_open(id: int) -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != parent.get_multiplayer_authority():
		return
	_open(id)
