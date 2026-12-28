class_name InteractionController extends Node
## Local player: checks what the player looks at, shows it on the reticle and
## asks to pick items up. Server: puts them into the inventory.

## Emitted for the local player when something went into its inventory.
signal item_picked_up(item: ItemData)

@export var parent: Player
@export var interaction_raycast: RayCast3D
@export var reticle: Reticle
@export var inventory: InventoryComponent
@export var inventory_sync: InventorySyncComponent
@export var harvest: HarvestComponent
@export var loot: LootComponent
@export var forage: ForageComponent
@export var revive: ReviveComponent
@export var carry: CarryComponent
@export var melee: MeleeComponent
@export var build: BuildComponent
@export var campfire: CampfireUseComponent
@export var eat: EatComponent
@export var ride: RideComponent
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
	if !inventory or !inventory_sync:
		push_error("No inventory or inventory sync component found in interaction controller")
		return
	inventory_sync.register(&"pickup", [TYPE_NODE_PATH], _predict_pickup, _perform_pickup)
	if !parent.is_local:
		return
	if !interaction_raycast:
		push_error("No interaction raycast found in interaction controller")
	if !reticle:
		push_error("No reticle found in interaction controller")
	if !harvest:
		push_error("No harvest component found in interaction controller")
	if !loot or !forage:
		push_error("No loot or forage component found in interaction controller")
	if !revive or !carry:
		push_error("No revive or carry component found in interaction controller")
	if !melee:
		push_error("No melee component found in interaction controller")
	if !build or !campfire or !eat or !ride:
		push_error("No build, campfire use, eat or ride component found in interaction controller")
	if !parent.entity_spawner:
		push_error("No entity spawner on the player for interaction controller")

func _process(_delta: float) -> void:
	if !parent or !parent.is_local:
		return

	reticle.change_reticle("default")

	if parent.is_inventory_open or parent.is_typing or parent.is_dead or parent.is_knocked:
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
		reticle.change_reticle("default", "", eat.progress, eat.get_prompt())
		return

	# On a raft the interact key leaves it. The hands can only fight and eat.
	if ride and parent.is_riding:
		current_object = null
		interaction_component = null
		if Input.is_action_just_pressed("interact"):
			ride.request_leave()
		elif ride.is_new():
			reticle.change_reticle("grab", "Leave the raft")
		else:
			_show_hands()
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

	if ride and ride.get_target():
		reticle.change_reticle("blocked" if ride.get_target().is_full() else "grab", ride.get_prompt())
		if Input.is_action_just_pressed("interact"):
			ride.request_board()
		return

	if loot and loot.target:
		if loot.target.is_open:
			reticle.change_reticle("blocked", "Empty")
		else:
			reticle.change_reticle("grab", "Hold to open %s" % loot.target.data.container_name, loot.progress)
		return

	if forage and is_instance_valid(forage.target):
		reticle.change_reticle("grab", "Pick %s" % forage.target.data.plant_name)
		if Input.is_action_just_pressed("interact"):
			forage.pick()
		return

	var harvest_target := harvest.get_target() if harvest else null
	if harvest_target:
		var reticle_name := "chop" if harvest.has_best_tool(harvest_target) else "punch"
		if !harvest.can_damage(harvest_target):
			reticle_name = "blocked"
		reticle.change_reticle(reticle_name, harvest.get_verb(harvest_target))
		return

	_show_hands()

static func find_in(node: Node) -> InteractionController:
	return ComponentFinder.find(node, InteractionController) as InteractionController

# What the block key does with the item in hand.
func _show_hands() -> void:
	# With food in hand the block key eats.
	if eat and eat.get_food():
		if eat.can_eat():
			reticle.change_reticle("default", "", 0.0, eat.get_prompt())
		return

	# Shown without asking for the friendly fire rule, which only the host knows.
	if melee and parent.can_use_tools() and melee.is_facing_fighter():
		reticle.change_reticle("default", "", 0.0, "Hold to block, tap to parry")

# The ghost's prompts, or why there is none. False if there is nothing to say.
func _show_build() -> bool:
	if !build.message.is_empty():
		reticle.change_reticle("blocked", build.message)
	elif !build.is_choosing():
		return false
	else:
		var is_ok := build.problem.is_empty()
		var text := "Place %s" % build.get_build_name() if is_ok else build.problem
		var next := build.get_next_name()
		if !next.is_empty():
			text += " (B: %s)" % next
		reticle.change_reticle("chop" if is_ok else "blocked", text, 0.0, "Cancel")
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

	if inventory.get_available_space_for(item_comp.item_data) > 0:
		inventory_sync.request(&"pickup", [item.get_path()])

# Another player may be faster, so it only shows once the server has decided.
func _predict_pickup(_item_path: NodePath) -> bool:
	return true

# Server and singleplayer. What doesn't fit stays in the world.
func _perform_pickup(item_path: NodePath) -> bool:
	var item := get_node_or_null(item_path) as RigidBody3D
	if !item or !parent.has_free_hands() or item.global_position.distance_to(parent.global_position) > server_reach:
		return false
	# Taken or merged into another one a moment ago.
	if !parent.entity_spawner.get_world_items().has(item):
		return false
	var item_comp := InteractionComponent.find_in(item)
	if !item_comp or !item_comp.item_data:
		return false
	var data := item_comp.item_data
	var leftover := inventory.add_item(data, item_comp.quantity, item_comp.durability)
	if leftover == item_comp.quantity:
		return false
	if leftover == 0:
		parent.entity_spawner.remove_world_item(item)
	else:
		item_comp.quantity = leftover
	if parent.is_local:
		item_picked_up.emit(data)
	else:
		_show_pickup.rpc_id(parent.get_multiplayer_authority(), data.resource_path)
	return true

# Owning client. Only for the sound, so a lost packet skips one.
@rpc("any_peer", "call_remote", "unreliable")
func _show_pickup(item_path: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and parent.is_local:
		item_picked_up.emit(load(item_path) as ItemData)
