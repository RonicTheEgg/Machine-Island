class_name CookingComponent extends Node
## The food hanging over a fire. It cooks while the fire burns, waits while it is
## out, and stays cooked until someone takes it.
## Server: decides and times everything. Every peer knows what hangs where, sent
## whole with every change.

## Every peer.
signal slots_changed

@export var parent: Structure
@export var health: HealthComponent
@export var fuel: FuelComponent
@export_range(1, 20) var slot_count: int = 6

## Every peer, read only. What hangs in each slot, null for an empty one.
var slots: Array[ItemData] = []

# Server. How long each piece has been over the burning fire, in seconds.
var _cooked_for: PackedFloat32Array = []

func _enter_tree() -> void:
	slots.resize(slot_count)
	_cooked_for.resize(slot_count)

func _ready() -> void:
	set_process(false)
	if !parent or !health or !fuel:
		push_error("cooking component is missing a reference")
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_state.rpc_id(1)
		return
	health.died.connect(_on_died)
	set_process(true)

# Server and singleplayer.
func _process(delta: float) -> void:
	if !fuel.is_lit():
		return
	var has_changed := false
	for i: int in slots.size():
		if slots[i] == null or is_cooked(slots[i]):
			continue
		_cooked_for[i] += delta
		if _cooked_for[i] >= slots[i].food_data.cook_time:
			slots[i] = slots[i].food_data.cooked_item
			has_changed = true
	if has_changed:
		_send()

static func find_in(node: Node) -> CookingComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is CookingComponent:
			return child as CookingComponent
	return null

static func is_cooked(item: ItemData) -> bool:
	return item.food_data.cooked_item == null

## Every peer. True if the item can be cooked here and a slot is free.
func can_hang(item: ItemData) -> bool:
	return item != null and item.food_data != null and !is_cooked(item) and slots.has(null)

## Every peer. What comes off next: cooked food first, then raw. null if empty.
func get_takeable() -> ItemData:
	var raw: ItemData = null
	for item: ItemData in slots:
		if item and is_cooked(item):
			return item
		if item and raw == null:
			raw = item
	return raw

## Server and singleplayer.
func hang(item: ItemData) -> bool:
	if !can_hang(item):
		return false
	var index := slots.find(null)
	slots[index] = item
	_cooked_for[index] = 0.0
	_send()
	return true

## Server and singleplayer. Takes one of this item off. False if there is none.
func take(item: ItemData) -> bool:
	var index := slots.find(item) if item else -1
	if index < 0:
		return false
	slots[index] = null
	_send()
	return true

# Server and singleplayer.
func _send() -> void:
	slots_changed.emit()
	if NetworkHandler.using_multiplayer:
		_receive_slots.rpc(_pack())

func _pack() -> PackedStringArray:
	var paths: PackedStringArray = []
	for item: ItemData in slots:
		paths.append(item.resource_path if item else "")
	return paths

# Server and singleplayer.
func _on_died() -> void:
	if !parent.entity_spawner:
		return
	for item: ItemData in slots:
		if item:
			parent.entity_spawner.scatter_item(item, 1, parent.global_position)

# Server. For a peer that just got this campfire.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		_receive_slots.rpc_id(multiplayer.get_remote_sender_id(), _pack())

# Clients.
@rpc("authority", "call_remote", "reliable")
func _receive_slots(paths: PackedStringArray) -> void:
	for i: int in mini(paths.size(), slots.size()):
		slots[i] = load(paths[i]) as ItemData if !paths[i].is_empty() else null
	slots_changed.emit()
