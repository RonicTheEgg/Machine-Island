class_name InteractionController extends Node

@export var parent: Player
@export var interaction_raycast: RayCast3D
@export var reticle: Reticle
@export var inventory: InventoryComponent

var current_object: Object
var interaction_component: InteractionComponent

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

func _process(_delta: float) -> void:
	if !parent or !parent.is_local:
		return

	reticle.change_reticle("default")

	if parent.is_inventory_open:
		current_object = null
		interaction_component = null
		return

	var potential_object: Object = interaction_raycast.get_collider()

	if potential_object is Node:
		var target_comp := potential_object.get_node_or_null("InteractionComponent") as InteractionComponent
		if target_comp:
			interaction_component = target_comp
			reticle.change_reticle("grab")

			if Input.is_action_just_pressed("interact"):
				current_object = potential_object
				if interaction_component.interaction_type == InteractionComponent.InteractionType.ITEM:
					if !interaction_component.item_collected.is_connected(_on_item_collected):
						interaction_component.item_collected.connect(_on_item_collected, CONNECT_ONE_SHOT)
				interaction_component.interact()
			return

	current_object = null
	interaction_component = null

func _on_item_collected(item: Node) -> void:
	if !parent.is_local or !inventory:
		return

	var item_comp := item.get_node_or_null("InteractionComponent") as InteractionComponent
	if !item_comp or !item_comp.item_data:
		push_warning("Collected item is missing ItemData on its InteractionComponent: ", item)
		return

	# Singleplayer or Host
	if !NetworkHandler.using_multiplayer or multiplayer.is_server():
		var item_path := item.get_path()
		var leftover := inventory.add_item(item_comp.item_data, item_comp.quantity)
		if leftover == 0:
			if NetworkHandler.using_multiplayer:
				_despawn_world_item.rpc(item_path)
			item.queue_free()
		else:
			item_comp.quantity = leftover
		return

	# Multiplayer Client: ask host to validate and despawn the item
	var available_space := inventory.get_available_space_for(item_comp.item_data)
	if available_space > 0:
		_request_pickup_item.rpc_id(1, item.get_path(), available_space)

@rpc("any_peer", "call_remote", "reliable")
func _request_pickup_item(item_path: NodePath, max_amount: int) -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server():
		return

	var item := get_node_or_null(item_path)
	if !item:
		return

	var item_comp := item.get_node_or_null("InteractionComponent") as InteractionComponent
	if !item_comp or !item_comp.item_data:
		return

	var taken := mini(max_amount, item_comp.quantity)
	if taken <= 0:
		return

	item_comp.quantity -= taken
	var data_path := item_comp.item_data.resource_path

	if item_comp.quantity <= 0:
		item.queue_free()
		_despawn_world_item.rpc(item_path)

	var sender_id := multiplayer.get_remote_sender_id()
	_confirm_pickup_item.rpc_id(sender_id, data_path, taken)

@rpc("any_peer", "call_remote", "reliable")
func _confirm_pickup_item(item_path: String, amount: int) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if !parent.is_local:
		return
	var data := load(item_path) as ItemData
	if data and inventory:
		inventory.add_item(data, amount)

@rpc("any_peer", "call_remote", "reliable")
func _despawn_world_item(item_path: NodePath) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	var item := get_node_or_null(item_path)
	if item:
		item.queue_free()
