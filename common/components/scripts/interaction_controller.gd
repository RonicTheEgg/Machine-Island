class_name InteractionController extends Node
## Local player: checks what the player looks at, shows it on the reticle and
## picks items up. The pickup RPCs run on the server and the owning client.

## Emitted for the local player when something went into its inventory.
signal item_picked_up(item: ItemData)

@export var parent: Player
@export var interaction_raycast: RayCast3D
@export var reticle: Reticle
@export var inventory: InventoryComponent
@export var harvest: HarvestComponent
@export var loot: LootComponent
@export var revive: ReviveComponent
@export var carry: CarryComponent
@export var melee: MeleeComponent
@export var build: BuildComponent
@export var campfire: CampfireUseComponent
@export var eat: EatComponent
## Distance to an item the server accepts, from the player's feet, in metres.
@export var server_reach: float = 8.0

var current_object: Object
var interaction_component: InteractionComponent

# Last collider looked at and its InteractionComponent, so find_in() (a
# recursive search) only runs when the raycast hits something new.
var _cached_collider : Object = null
var _cached_component : InteractionComponent = null

func _ready() -> void:
	if !parent:
		push_error("No parent found in interaction controller")
		return
	if !parent.is_local:
		return
	if !interaction_raycast:
		push_error("No interaction raycast found in interaction controller")
	if !reticle:
		push_error("No reticle found in interaction controller")
	if !inventory:
		push_error("No inventory component found in interaction controller")
	if !harvest:
		push_error("No harvest component found in interaction controller")
	if !loot:
		push_error("No loot component found in interaction controller")
	if !revive or !carry:
		push_error("No revive or carry component found in interaction controller")
	if !melee:
		push_error("No melee component found in interaction controller")
	if !build or !campfire or !eat:
		push_error("No build, campfire use or eat component found in interaction controller")
	if !parent.entity_spawner:
		push_error("No entity spawner on the player for interaction controller")

func _process(_delta: float) -> void:
	if !parent or !parent.is_local:
		return

	reticle.change_reticle("default")

	if parent.is_inventory_open or parent.is_dead or parent.is_knocked:
		current_object = null
		interaction_component = null
		return

	if build and _show_build():
		current_object = null
		interaction_component = null
		return

	if eat and eat.progress > 0.0:
		current_object = null
		interaction_component = null
		reticle.change_reticle("default", "", eat.progress, "Hold to eat")
		return

	# Hands full: only the carry key does something.
	if parent.is_carrying:
		current_object = null
		interaction_component = null
		reticle.change_reticle("default", "", 0.0, "Put down")
		return

	if revive and (revive.target or revive.progress > 0.0):
		current_object = null
		interaction_component = null
		# Carrying doesn't work during a revive.
		var carry_text := "Carry" if carry and carry.get_target() else ""
		reticle.change_reticle("grab", "Hold to revive", revive.progress, carry_text)
		return

	# Swimmers can't revive, only bring the other one ashore.
	if parent.is_swimming and carry and carry.get_target():
		current_object = null
		interaction_component = null
		reticle.change_reticle("grab", "", 0.0, "Carry")
		return
	if !parent.has_free_hands():
		current_object = null
		interaction_component = null
		return

	var potential_object: Object = interaction_raycast.get_collider()

	if potential_object is Node:
		var target_comp := _get_interaction_component(potential_object)
		if target_comp:
			interaction_component = target_comp
			reticle.change_reticle("grab", _get_item_prompt(target_comp))

			if Input.is_action_just_pressed("interact"):
				current_object = potential_object
				if interaction_component.interaction_type == InteractionComponent.InteractionType.ITEM:
					if !interaction_component.item_collected.is_connected(_on_item_collected):
						interaction_component.item_collected.connect(_on_item_collected, CONNECT_ONE_SHOT)
				interaction_component.interact()
			return

	current_object = null
	interaction_component = null

	if campfire and campfire.target:
		reticle.change_reticle("blocked" if campfire.is_hint else "grab", campfire.prompt, campfire.progress)
		return

	if loot and loot.target:
		if loot.target.is_open:
			reticle.change_reticle("blocked", "Empty")
		else:
			reticle.change_reticle("grab", "Hold to open %s" % loot.target.data.container_name, loot.progress)
		return

	var harvest_target := harvest.get_target() if harvest else null
	if harvest_target:
		var reticle_name := "chop" if harvest.has_best_tool(harvest_target) else "punch"
		if !harvest.can_damage(harvest_target):
			reticle_name = "blocked"
		reticle.change_reticle(reticle_name, harvest.get_verb(harvest_target))
		return

	# With food in hand the block key eats.
	if eat and eat.get_food():
		if eat.can_eat():
			reticle.change_reticle("default", "", 0.0, "Hold to eat")
		return

	# Shown without asking for the friendly fire rule, which only the host knows.
	if melee and parent.can_use_tools() and melee.is_facing_fighter():
		reticle.change_reticle("default", "", 0.0, "Hold to block, tap to parry")

static func find_in(node : Node) -> InteractionController:
	if node == null:
		return null
	for child : Node in node.find_children("*", "", true, false):
		if child is InteractionController:
			return child as InteractionController
	return null

# The ghost's prompts, or why there is none. False if there is nothing to say.
func _show_build() -> bool:
	if !build.message.is_empty():
		reticle.change_reticle("blocked", build.message)
	elif !build.is_choosing():
		return false
	elif build.problem.is_empty():
		reticle.change_reticle("chop", "Place %s" % build.get_build_name(), 0.0, "Cancel")
	else:
		reticle.change_reticle("blocked", build.problem, 0.0, "Cancel")
	return true

func _get_item_prompt(component : InteractionComponent) -> String:
	if !component.item_data:
		return ""
	if component.quantity > 1:
		return "%s (%d)" % [component.item_data.item_name, component.quantity]
	return component.item_data.item_name

func _get_interaction_component(node : Node) -> InteractionComponent:
	if node != _cached_collider or !is_instance_valid(_cached_component):
		_cached_collider = node
		_cached_component = InteractionComponent.find_in(node)
	return _cached_component

func _on_item_collected(item: Node) -> void:
	if !parent.is_local or !inventory:
		return

	var item_comp := InteractionComponent.find_in(item)
	if !item_comp or !item_comp.item_data:
		push_warning("Collected item is missing ItemData: ", item)
		return

	# Singleplayer or host
	if !NetworkHandler.using_multiplayer or multiplayer.is_server():
		var leftover := inventory.add_item(item_comp.item_data, item_comp.quantity, item_comp.durability)
		if leftover < item_comp.quantity:
			item_picked_up.emit(item_comp.item_data)
		if leftover == 0:
			parent.entity_spawner.remove_world_item(item)
		else:
			item_comp.quantity = leftover
		return

	# Client: ask the host
	var available_space := inventory.get_available_space_for(item_comp.item_data)
	if available_space > 0:
		_request_pickup_item.rpc_id(1, item.get_path(), available_space)

@rpc("any_peer", "call_remote", "reliable")
func _request_pickup_item(item_path: NodePath, max_amount: int) -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	# Only the player's owner may pick up with it, and only what is in reach.
	if sender_id != parent.get_multiplayer_authority() or !parent.has_free_hands():
		return

	var item := get_node_or_null(item_path) as Node3D
	if !item or item.global_position.distance_to(parent.global_position) > server_reach:
		return
	var item_comp := InteractionComponent.find_in(item)
	if !item_comp or !item_comp.item_data:
		return

	var taken := mini(max_amount, item_comp.quantity)
	if taken <= 0:
		return

	item_comp.quantity -= taken
	_confirm_pickup_item.rpc_id(sender_id, item_comp.item_data.resource_path, taken, item_comp.durability)

	if item_comp.quantity <= 0:
		parent.entity_spawner.remove_world_item(item)

@rpc("any_peer", "call_remote", "reliable")
func _confirm_pickup_item(item_path: String, amount: int, durability: int) -> void:
	if multiplayer.get_remote_sender_id() != 1 or !parent.is_local:
		return
	var data := load(item_path) as ItemData
	if data and inventory:
		inventory.add_or_drop(data, amount, durability)
		item_picked_up.emit(data)
