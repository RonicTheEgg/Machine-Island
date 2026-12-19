class_name FuelComponent extends Node
## How long a fire still burns. Every peer counts down by itself; the server adds
## fuel and sends the whole time with every change, so nothing is sent while it burns.

## Every peer. It caught fire or went out.
signal lit_changed(is_lit: bool)

## What can be added.
@export var fuel_item: ItemData
## How long one of them burns.
@export_range(1.0, 3600.0, 1.0, "suffix:s") var time_per_item: float = 120.0
## Nothing more fits above this.
@export_range(1.0, 7200.0, 1.0, "suffix:s") var max_time: float = 600.0
## How long a new fire burns.
@export_range(0.0, 7200.0, 1.0, "suffix:s") var start_time: float = 120.0

## Every peer. Read only.
var time_left: float = 0.0

func _enter_tree() -> void:
	time_left = start_time

func _ready() -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_state.rpc_id(1)

func _process(delta: float) -> void:
	if time_left > 0.0:
		_show(maxf(time_left - delta, 0.0))

static func find_in(node: Node) -> FuelComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is FuelComponent:
			return child as FuelComponent
	return null

## Every peer.
func is_lit() -> bool:
	return time_left > 0.0

## Every peer. False while one more wouldn't fit.
func has_room() -> bool:
	return time_left + time_per_item <= max_time

## Server and singleplayer. Adds one item, which also lights a dead fire.
func add() -> bool:
	if !has_room():
		return false
	_show(time_left + time_per_item)
	if NetworkHandler.using_multiplayer:
		_receive_state.rpc(time_left)
	return true

func _show(time: float) -> void:
	var was_lit := is_lit()
	time_left = time
	if was_lit != is_lit():
		lit_changed.emit(is_lit())

# Server. For a peer that just got this fire.
@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		_receive_state.rpc_id(multiplayer.get_remote_sender_id(), time_left)

# Clients.
@rpc("authority", "call_remote", "reliable")
func _receive_state(time: float) -> void:
	_show(time)
