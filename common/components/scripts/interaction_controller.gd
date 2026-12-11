class_name InteractionController extends Node

@export var parent: Node3D
@export var interaction_raycast: RayCast3D
@export var reticle: Reticle
@export var inventory_component: InventoryComponent

var current_object: Object
var interaction_component: InteractionComponent

func _ready() -> void:
	if not parent:
		push_error("No parent found in interaction controller")
	if not interaction_raycast:
		push_error("No interaction raycast found in interaction controller")
	if not reticle:
		push_error("No reticle found in interaction controller")
	if not inventory_component:
		push_error("No inventory component found in interaction controller")

func _process(_delta: float) -> void:
	reticle.change_reticle("default")
	var potential_object: Object = interaction_raycast.get_collider()

	if potential_object is Node:
		var target_comp := potential_object.get_node_or_null("InteractionComponent") as InteractionComponent
		if target_comp:
			interaction_component = target_comp
			reticle.change_reticle("grab")

			if Input.is_action_just_pressed("interact"):
				current_object = potential_object
				if interaction_component.interaction_type == InteractionComponent.InteractionType.ITEM:
					if not interaction_component.item_collected.is_connected(_on_item_collected):
						interaction_component.item_collected.connect(_on_item_collected, CONNECT_ONE_SHOT)
				interaction_component.interact()
			return

	current_object = null
	interaction_component = null

func _on_item_collected(item: Node) -> void:
	if not inventory_component:
		return

	var item_comp := item.get_node_or_null("InteractionComponent") as InteractionComponent
	if not item_comp or not item_comp.item_data:
		push_warning("Collected item is missing ItemData on its InteractionComponent: ", item)
		return

	var leftover := inventory_component.add_item(item_comp.item_data, item_comp.quantity)
	if leftover == 0:
		item.queue_free()
	else:
		item_comp.quantity = leftover
