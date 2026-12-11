class_name InventoryComponent extends Node

signal inventory_changed

@export var parent: Player
@export var slot_count: int = 20
@export var drop_origin: Node3D
@export var drop_distance: float = 1.2
@export var throw_force: float = 4.5

var slots: Array[InventorySlot] = []

func _ready() -> void:
	if !parent:
		push_error("No parent assigned to inventory component")
		return
	if !parent.is_local:
		return

	slots.resize(slot_count)
	for i in range(slot_count):
		slots[i] = InventorySlot.new()

func add_item(data: ItemData, amount: int = 1) -> int:
	if !parent.is_local or data == null or amount <= 0:
		return amount

	var remaining := amount

	# 1. Fill existing partial stacks
	for slot in slots:
		if !slot.is_empty() and slot.item_data == data and slot.quantity < data.stack_size:
			var space := data.stack_size - slot.quantity
			var to_add := mini(space, remaining)
			slot.quantity += to_add
			remaining -= to_add
			if remaining == 0:
				inventory_changed.emit()
				return 0

	# 2. Fill empty slots
	for slot in slots:
		if slot.is_empty():
			var to_add := mini(data.stack_size, remaining)
			slot.item_data = data
			slot.quantity = to_add
			remaining -= to_add
			if remaining == 0:
				inventory_changed.emit()
				return 0

	if remaining != amount:
		inventory_changed.emit()
	return remaining

func get_available_space_for(data: ItemData) -> int:
	if !parent.is_local or data == null:
		return 0

	var space := 0
	for slot in slots:
		if slot.is_empty():
			space += data.stack_size
		elif slot.item_data == data and slot.quantity < data.stack_size:
			space += data.stack_size - slot.quantity
	return space

func remove_at(index: int, amount: int = 1) -> void:
	if !parent.is_local:
		return
	if index < 0 or index >= slots.size():
		return
	var slot := slots[index]
	if slot.is_empty():
		return

	slot.quantity -= amount
	if slot.quantity <= 0:
		slot.clear()
	inventory_changed.emit()

func drop_item(index: int, amount: int = 1) -> void:
	if !parent.is_local:
		return
	if index < 0 or index >= slots.size():
		return
	var slot := slots[index]
	if slot.is_empty():
		return

	var data := slot.item_data
	if data.world_scene_path.is_empty():
		push_warning("Cannot drop item without world_scene_path assigned: ", data.item_name)
		return

	var actual_amount := mini(amount, slot.quantity)
	remove_at(index, actual_amount)

	var origin := drop_origin if drop_origin else parent
	var forward := -origin.global_basis.z if origin else Vector3.FORWARD
	var spawn_pos := (origin.global_position if origin else Vector3.ZERO) + forward * drop_distance
	var throw_vel := forward * throw_force + Vector3.UP * 2.0

	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_drop_item.rpc_id(1, data.resource_path, actual_amount, spawn_pos, throw_vel)
	else:
		_spawn_world_item(data.resource_path, actual_amount, spawn_pos, throw_vel)

# Runs on the host (peer 1) when any client drops an item — do NOT check parent.is_local here
@rpc("any_peer", "call_remote", "reliable")
func _request_drop_item(item_path: String, amount: int, spawn_pos: Vector3, throw_vel: Vector3) -> void:
	if !NetworkHandler.using_multiplayer or !multiplayer.is_server():
		return
	_spawn_world_item(item_path, amount, spawn_pos, throw_vel)

func _spawn_world_item(item_path: String, amount: int, spawn_pos: Vector3, throw_vel: Vector3) -> void:
	var data := load(item_path) as ItemData
	if !data or data.world_scene_path.is_empty():
		return

	var scene := load(data.world_scene_path) as PackedScene
	if !scene:
		push_error("Failed to load world scene at path: ", data.world_scene_path)
		return

	var entity_root := get_tree().root.get_node_or_null("MainGame/World/EntityRoot")
	if !entity_root:
		push_error("MainGame/World/EntityRoot not found when dropping item!")
		return

	var dropped := scene.instantiate() as Node3D
	var interaction_comp := dropped.get_node_or_null("InteractionComponent") as InteractionComponent
	if interaction_comp:
		interaction_comp.quantity = amount

	entity_root.add_child(dropped, true)
	dropped.global_position = spawn_pos

	if dropped is RigidBody3D:
		dropped.linear_velocity = throw_vel
