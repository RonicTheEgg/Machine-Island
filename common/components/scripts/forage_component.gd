class_name ForageComponent extends Node
## Lets the player pick wild plants. Owning peer: finds the plant being looked at;
## InteractionController shows it and calls pick(). Server: checks who picks and
## how far away, then puts what comes off into the inventory.

## Physics layer 4, "Interactable". Bushes are only there, so nothing walks into
## them and no swing hits them.
const PLANT_MASK: int = 8

@export var parent: Player
@export var inventory: InventoryComponent
@export var inventory_sync: InventorySyncComponent
## Plants are looked for along this ray, up to whatever it hits.
@export var raycast: RayCast3D
## The luck for the seeds.
@export var effects: StatusEffectComponent
## Distance the server accepts, from the player's feet: the raycast's 4 m plus
## some for lag.
@export var server_reach: float = 7.0

## Local player. The ripe plant being looked at, or null.
var target: ForageableComponent = null

var _cached_collider: Object = null
var _cached_target: ForageableComponent = null
var _registry: ForageRegistryComponent = null

func _ready() -> void:
	set_physics_process(false)
	if !parent or !inventory or !inventory_sync or !raycast or !effects:
		push_error("forage component is missing a reference")
		return
	inventory_sync.register(&"forage", [TYPE_INT], _predict_pick, _perform_pick)
	set_physics_process(parent.is_local)
	if parent.is_local and NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_state_when_ready()

func _physics_process(_delta: float) -> void:
	target = _find_target()

static func find_in(node: Node) -> ForageComponent:
	return ComponentFinder.find(node, ForageComponent) as ForageComponent

## Owning peer. Picks the target.
func pick() -> void:
	if is_instance_valid(target):
		inventory_sync.request(&"forage", [target.id])

func _find_target() -> ForageableComponent:
	if parent.is_inventory_open or !parent.has_free_hands():
		return null
	var from := raycast.global_position
	var to := raycast.to_global(raycast.target_position)
	if raycast.is_colliding():
		to = raycast.get_collision_point()
	var query := PhysicsRayQueryParameters3D.create(from, to, PLANT_MASK)
	var collider: Object = parent.get_world_3d().direct_space_state.intersect_ray(query).get("collider")
	if collider == null:
		return null
	# find_in() is a recursive search, so only run it for a new collider.
	if collider != _cached_collider or !is_instance_valid(_cached_target):
		_cached_collider = collider
		_cached_target = ForageableComponent.find_in(collider as Node)
	return _cached_target if _cached_target and _cached_target.is_ripe else null

func _get_registry() -> ForageRegistryComponent:
	if !is_instance_valid(_registry) and parent.level_manager:
		_registry = ForageRegistryComponent.find_in(parent.level_manager.get_level())
	return _registry

# Owning client. Plants picked before it joined.
func _request_state_when_ready() -> void:
	if parent.level_manager == null:
		return
	if !parent.level_manager.has_level():
		await parent.level_manager.level_loaded
	var registry := _get_registry()
	if registry:
		registry.request_state()

# Another player may be faster, so it only shows once the server has decided.
func _predict_pick(_id: int) -> bool:
	return true

# Server and singleplayer. What doesn't fit falls to the ground.
func _perform_pick(id: int) -> bool:
	var registry := _get_registry()
	if !registry or !parent.has_free_hands() or registry.get_distance(id, parent.global_position) > server_reach:
		return false
	if !registry.pick(id, parent.get_multiplayer_authority()):
		return false
	var data := registry.field.get_data(id)
	_give(data.item, data.roll_amount())
	if data.roll_seed(effects.get_strength(StatusEffectData.Kind.LUCK)):
		_give(data.seed_item, 1)
	return true

func _give(item: ItemData, amount: int) -> void:
	var left := inventory.add_item(item, amount)
	if left > 0 and parent.entity_spawner:
		var forward := parent.global_basis.z
		parent.entity_spawner.spawn_dropped_item(item.world_scene_path,
			parent.global_position + forward * 0.8 + Vector3.UP * 1.5, forward + Vector3.UP, left)
