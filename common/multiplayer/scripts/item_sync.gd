class_name ItemSync extends Node
## Keeps the items lying in the world the same on every peer. Only events are
## sent: an item appears, comes to rest, changes its quantity, merges or goes.
## Every peer simulates the fall by itself in between.
## Server: the only one that adds, changes and removes items. Packs the events
## for each peer into small batches that can't go over the relay's limit.
## Clients: apply the batches, and ask for everything again if one got lost.

## Server and singleplayer. An item came to rest.
signal item_settled(item: RigidBody3D)

enum Event {
	## Appears, or moves on from here. Falls with a velocity.
	SPAWN,
	## Appears, or lies here. At rest.
	PLACE,
	## Came to rest here.
	REST,
	QUANTITY,
	REMOVE,
	## Glides into another item and is gone.
	MERGE,
	## The whole state follows, for a new peer or after a lost batch.
	STATE_BEGIN,
	STATE_END,
}

# Items placed in the level get ids from here on, the same on every peer.
const _LEVEL_IDS: int = 1 << 30
# A client waits this long for a missing state before it asks again, in seconds.
const _STATE_TIMEOUT: float = 5.0
# Closer than this to its resting place an item isn't moved, in metres.
const _REST_TOLERANCE: float = 0.01

## Where dropped items are added.
@export var entity_root: Node3D
@export var level_manager: LevelManager
## Time between two batches.
@export_range(0.02, 1.0, 0.01, "suffix:s") var send_interval: float = 0.1
## Biggest batch in bytes. With send_interval this caps the traffic per peer: 1000
## bytes ten times a second is a seventh of what the relay allows.
@export var max_batch: int = 1000
## How often clients hear which batch was the last, to notice a lost one.
@export_range(0.5, 30.0, 0.5, "suffix:s") var check_interval: float = 2.0
## How long an item takes to glide to its place or into another item.
@export_range(0.0, 2.0, 0.05, "suffix:s") var glide_time: float = 0.2

# Every peer.
var _items: Dictionary[int, RigidBody3D] = {}
# Server.
var _next_id: int = 1
var _queues: Dictionary[int, Array] = {}
var _sequences: Dictionary[int, int] = {}
# The last batch of each peer at the previous check. It had time to arrive.
var _checked: Dictionary[int, int] = {}
var _send_left: float = 0.0
var _check_left: float = 0.0
# Client.
var _rests: Dictionary[int, Transform3D] = {}
var _sequence: int = 0
var _state_wait: float = 0.0
var _unconfirmed: Dictionary[int, bool] = {}
var _is_reading_state: bool = false

func _ready() -> void:
	if !entity_root or !level_manager:
		push_error("item sync is missing a reference")
		set_process(false)
		return
	level_manager.level_loaded.connect(_on_level_loaded)
	level_manager.level_unloading.connect(_on_level_unloading)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

func _process(delta: float) -> void:
	if _state_wait > 0.0:
		_state_wait -= delta
		if _state_wait <= 0.0:
			request_state()
	if _queues.is_empty():
		return
	_send_left -= delta
	if _send_left <= 0.0:
		_send_left = send_interval
		for id: int in _queues:
			_send_batch(id)
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = check_interval
		for id: int in _queues:
			_check_sequence.rpc_id(id, _checked.get(id, 0))
			_checked[id] = _sequences[id]

static func find_in(node: Node) -> ItemSync:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ItemSync:
			return child as ItemSync
	return null

## Server and singleplayer. Puts an item into the world. Returns null on failure.
func spawn_item(scene_path: String, at: Vector3, velocity: Vector3, quantity: int, durability: int = -1) -> RigidBody3D:
	if !_is_server():
		return null
	var scene_id := ResourceLoader.get_resource_uid(scene_path)
	if scene_path.begins_with("uid://"):
		scene_id = ResourceUID.text_to_id(scene_path)
	var id := _next_id
	_next_id += 1
	var item := _create(id, scene_id, Transform3D(Basis.IDENTITY, at), quantity, durability)
	if item == null:
		return null
	item.linear_velocity = velocity
	_queue(_write_item(id, item))
	return item

## Server and singleplayer. Takes an item out of the world.
func remove_item(item: Node) -> void:
	var id := _get_id(item)
	if id == 0 or !_is_server():
		return
	_queue(_write(Event.REMOVE, id).data_array)
	_forget(id)
	item.queue_free()

## Server and singleplayer. Moves what fits from some items into another one of
## the same kind. Emptied items glide into it.
func merge_items(target: RigidBody3D, sources: Array[RigidBody3D]) -> void:
	var target_id := _get_id(target)
	var into := InteractionComponent.find_in(target)
	if !_is_server() or target_id == 0 or into == null:
		return
	var space := into.item_data.stack_size - into.quantity
	var moved := 0
	for source: RigidBody3D in sources:
		var id := _get_id(source)
		var from := InteractionComponent.find_in(source)
		if id == 0 or from == null or from.item_data != into.item_data or source == target or moved >= space:
			continue
		var amount := mini(from.quantity, space - moved)
		moved += amount
		if amount < from.quantity:
			from.quantity -= amount
			continue
		var event := _write(Event.MERGE, id)
		event.put_u32(target_id)
		_queue(event.data_array)
		_forget(id)
		_glide_into(source, target)
	if moved > 0:
		into.quantity += moved

## Server and singleplayer. Sets an item moving again, for a body that walks
## into it. Every peer gets its new speed and simulates the rest by itself.
func push_item(item: RigidBody3D, velocity: Vector3) -> void:
	var id := _get_id(item)
	if id == 0 or !_is_server():
		return
	_wake(item)
	item.linear_velocity = velocity
	_queue(_write_item(id, item))

## Every peer. All items in the world.
func get_items() -> Array[RigidBody3D]:
	return _items.values()

## Every peer. Seconds since a dropped item appeared here. Items of the level are
## as old as the level.
func get_age(item: RigidBody3D) -> float:
	var since: int = item.get_meta(&"appeared_at", 0)
	return (Time.get_ticks_msec() - since) / 1000.0

## Client. Asks the server for every item, after loading the level.
func request_state() -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_state_wait = _STATE_TIMEOUT
		_request_state.rpc_id(1)

func _is_server() -> bool:
	return !NetworkHandler.using_multiplayer or multiplayer.is_server()

# --- Every peer ---

func _get_id(item: Node) -> int:
	var id: int = item.get_meta(&"item_id", 0) if is_instance_valid(item) else 0
	return id if _items.has(id) else 0

func _create(id: int, scene_id: int, at: Transform3D, quantity: int, durability: int) -> RigidBody3D:
	var scene: PackedScene = null
	if ResourceUID.has_id(scene_id):
		scene = load(ResourceUID.id_to_text(scene_id)) as PackedScene
	var item := scene.instantiate() as RigidBody3D if scene else null
	var interaction := InteractionComponent.find_in(item)
	if item == null or interaction == null:
		push_error("item sync can't create an item from scene %d" % scene_id)
		return null
	item.name = "Item_%d" % id
	item.transform = at
	item.set_meta(&"scene_id", scene_id)
	item.set_meta(&"appeared_at", Time.get_ticks_msec())
	interaction.quantity = quantity
	interaction.durability = durability
	entity_root.add_child(item)
	_register(id, item)
	return item

func _register(id: int, item: RigidBody3D) -> void:
	_items[id] = item
	item.set_meta(&"item_id", id)
	var interaction := InteractionComponent.find_in(item)
	interaction.quantity_changed.connect(_on_quantity_changed.bind(id))
	var settle := SettleComponent.find_in(item)
	if settle:
		settle.settled.connect(_on_settled.bind(id))

func _forget(id: int) -> void:
	_items.erase(id)
	_rests.erase(id)

func _on_level_loaded() -> void:
	var index := 0
	for node: Node in get_tree().get_nodes_in_group(InteractionComponent.GROUP):
		var interaction := node as InteractionComponent
		var item := interaction.parent as RigidBody3D
		if item and !entity_root.is_ancestor_of(item):
			_register(_LEVEL_IDS + index, item)
			index += 1

func _on_level_unloading() -> void:
	for id: int in _items.keys():
		if id >= _LEVEL_IDS:
			_forget(id)

func _on_settled(id: int) -> void:
	var item := _items.get(id) as RigidBody3D
	if item == null:
		return
	if !_is_server():
		# Woken and settled again without news from the server: it didn't move there.
		if _rests.has(id):
			_glide_to(item, _rests[id])
		return
	var event := _write(Event.REST, id)
	_put_transform(event, item.global_transform)
	_queue(event.data_array)
	item_settled.emit(item)

func _glide_to(item: RigidBody3D, at: Transform3D) -> void:
	_stop(item)
	if item.global_position.distance_to(at.origin) < _REST_TOLERANCE:
		item.global_transform = at
		return
	var tween := item.create_tween()
	tween.tween_property(item, "global_transform", at, glide_time)
	item.set_meta(&"glide", tween)

func _wake(item: RigidBody3D) -> void:
	if item.has_meta(&"glide"):
		(item.get_meta(&"glide") as Tween).kill()
		item.remove_meta(&"glide")
	var settle := SettleComponent.find_in(item)
	if settle:
		settle.wake()
	else:
		item.freeze = false

func _stop(item: RigidBody3D) -> void:
	if item.has_meta(&"glide"):
		(item.get_meta(&"glide") as Tween).kill()
		item.remove_meta(&"glide")
	var settle := SettleComponent.find_in(item)
	if settle:
		settle.stop()

# The item already counts as gone, so nobody can pick it up on the way.
func _glide_into(item: RigidBody3D, target: RigidBody3D) -> void:
	_stop(item)
	item.collision_layer = 0
	item.collision_mask = 0
	var label := StackLabelComponent.find_in(target)
	if label:
		label.hold(glide_time)
	var tween := item.create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(item, "global_position", target.global_position, glide_time)
	tween.tween_callback(item.queue_free)

# --- Server ---

func _on_quantity_changed(quantity: int, id: int) -> void:
	if !_is_server() or !_items.has(id):
		return
	var event := _write(Event.QUANTITY, id)
	event.put_u16(quantity)
	_queue(event.data_array)

func _on_peer_disconnected(id: int) -> void:
	_queues.erase(id)
	_sequences.erase(id)
	_checked.erase(id)

func _queue(event: PackedByteArray) -> void:
	for id: int in _queues:
		_queues[id].append(event)

func _send_batch(id: int) -> void:
	var queue := _queues[id]
	if queue.is_empty():
		return
	var batch := PackedByteArray()
	var count := 0
	while count < queue.size():
		var event: PackedByteArray = queue[count]
		if count > 0 and batch.size() + event.size() > max_batch:
			break
		batch.append_array(event)
		count += 1
	_queues[id] = queue.slice(count)
	_sequences[id] += 1
	_receive_batch.rpc_id(id, _sequences[id], batch)

func _write(type: Event, id: int) -> StreamPeerBuffer:
	var event := StreamPeerBuffer.new()
	event.put_u8(type)
	event.put_u32(id)
	return event

# Everything a peer needs to know about an item.
func _write_item(id: int, item: RigidBody3D) -> PackedByteArray:
	var interaction := InteractionComponent.find_in(item)
	var event := _write(Event.PLACE if item.freeze else Event.SPAWN, id)
	var scene_id: int = item.get_meta(&"scene_id", 0)
	event.put_64(scene_id)
	event.put_u16(interaction.quantity)
	event.put_16(interaction.durability)
	_put_transform(event, item.global_transform)
	if !item.freeze:
		for axis in 3:
			event.put_half(item.linear_velocity[axis])
	return event.data_array

func _put_transform(event: StreamPeerBuffer, at: Transform3D) -> void:
	for axis in 3:
		event.put_float(at.origin[axis])
	var turn := at.basis.get_rotation_quaternion()
	for value: float in [turn.x, turn.y, turn.z, turn.w]:
		event.put_half(value)

# Server. Starts over with this peer.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if !multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var queue: Array[PackedByteArray] = [_write(Event.STATE_BEGIN, 0).data_array]
	for id: int in _items:
		queue.append(_write_item(id, _items[id]))
	queue.append(_write(Event.STATE_END, 0).data_array)
	_queues[peer_id] = queue
	_sequences[peer_id] = _sequences.get(peer_id, 0)
	_checked[peer_id] = 0

# --- Clients ---

@rpc("authority", "call_remote", "reliable")
func _receive_batch(sequence: int, batch: PackedByteArray) -> void:
	var starts_state := !batch.is_empty() and batch[0] == Event.STATE_BEGIN
	if sequence != _sequence + 1 and !starts_state:
		_notice_loss()
		return
	_sequence = sequence
	var events := StreamPeerBuffer.new()
	events.data_array = batch
	while events.get_available_bytes() > 0:
		_apply(events)

# Unreliable, so it costs nothing that matters. Late ones are ignored.
@rpc("authority", "call_remote", "unreliable")
func _check_sequence(sequence: int) -> void:
	if sequence > _sequence:
		_notice_loss()

func _notice_loss() -> void:
	if _state_wait <= 0.0:
		push_warning("item sync missed a batch, asking for all items again")
		request_state()

func _apply(events: StreamPeerBuffer) -> void:
	var type := events.get_u8() as Event
	var id := events.get_u32()
	var item := _items.get(id) as RigidBody3D
	match type:
		Event.SPAWN, Event.PLACE:
			_apply_item(type, id, item, events)
		Event.REST:
			var at := _get_transform(events)
			if item:
				_rests[id] = at
				_glide_to(item, at)
		Event.QUANTITY:
			var quantity := events.get_u16()
			if item:
				InteractionComponent.find_in(item).quantity = quantity
		Event.REMOVE:
			if item:
				_forget(id)
				item.queue_free()
		Event.MERGE:
			var target := _items.get(events.get_u32()) as RigidBody3D
			if item:
				_forget(id)
				if target:
					_glide_into(item, target)
				else:
					item.queue_free()
		Event.STATE_BEGIN:
			_is_reading_state = true
			_unconfirmed.clear()
			for known: int in _items:
				_unconfirmed[known] = true
			# The state may take several batches.
			_state_wait = _STATE_TIMEOUT
		Event.STATE_END:
			_is_reading_state = false
			_state_wait = 0.0
			for gone: int in _unconfirmed:
				if _items.has(gone):
					var old := _items[gone]
					_forget(gone)
					old.queue_free()
			_unconfirmed.clear()

func _apply_item(type: Event, id: int, item: RigidBody3D, events: StreamPeerBuffer) -> void:
	var scene_id := events.get_64()
	var quantity := events.get_u16()
	var durability := events.get_16()
	var at := _get_transform(events)
	var velocity := Vector3.ZERO
	if type == Event.SPAWN:
		velocity = Vector3(events.get_half(), events.get_half(), events.get_half())
	if _is_reading_state:
		_unconfirmed.erase(id)
		_state_wait = _STATE_TIMEOUT
	if item == null:
		item = _create(id, scene_id, at, quantity, durability)
		if item == null:
			return
	else:
		var interaction := InteractionComponent.find_in(item)
		interaction.quantity = quantity
		interaction.durability = durability
		item.global_transform = at
	if type == Event.PLACE:
		_rests[id] = at
		_stop(item)
	else:
		# Pushed: it rests somewhere new, which the server will send.
		_rests.erase(id)
		_wake(item)
		item.linear_velocity = velocity

func _get_transform(events: StreamPeerBuffer) -> Transform3D:
	var origin := Vector3(events.get_float(), events.get_float(), events.get_float())
	var turn := Quaternion(events.get_half(), events.get_half(), events.get_half(), events.get_half())
	return Transform3D(Basis(turn.normalized()), origin)
