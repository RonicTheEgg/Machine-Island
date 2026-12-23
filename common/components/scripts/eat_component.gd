class_name EatComponent extends Node
## Eats the food in hand while the block key is held.
## Owning peer: reads the key, runs the hold and takes the food out of the
## inventory. Server: checks the request and applies what the food does. Every
## peer hears the bites: one unreliable RPC each, through the server.

@export var parent: Player
@export var inventory: InventoryComponent
@export var held_item: HeldItemComponent
@export var tool_component: ToolComponent
@export var health: HealthComponent
@export var hunger: HungerComponent
## The same key carries knocked players, which goes first.
@export var carry: CarryComponent
## Played with every bite, on every peer. Optional.
@export var bite_sound: SoundData
## Where the sound plays, above the player's feet, in metres.
@export var mouth_height: float = 2.8

## Owning peer. How far along eating is, 0 to 1.
var progress: float = 0.0

# Owning peer.
var _food_item: ItemData = null
var _was_carrying: bool = false
var _bites: int = 0
# Server.
var _last_eaten_msec: int = -100000

func _ready() -> void:
	set_process(false)
	if !parent or !inventory or !held_item or !tool_component or !health or !hunger or !carry:
		push_error("eat component is missing a reference")
		return
	set_process(parent.is_local)

# Owning peer.
func _process(delta: float) -> void:
	# A press that puts a carried player down doesn't start a meal.
	var was_carrying := _was_carrying
	_was_carrying = parent.is_carrying
	var item := held_item.get_held_item()
	if _food_item == null:
		if Input.is_action_just_pressed("block") and !was_carrying and can_eat():
			_food_item = item
			held_item.play_eat(item.food_data.eat_time)
		return
	if item != _food_item or !Input.is_action_pressed("block") or !can_eat():
		_stop()
		return
	progress += delta / _food_item.food_data.eat_time
	_play_due_bites()
	if progress >= 1.0:
		_stop()
		inventory.remove_at(inventory.selected_hotbar_index)
		_request(item)

static func find_in(node: Node) -> EatComponent:
	return ComponentFinder.find(node, EatComponent) as EatComponent

## Owning peer. The food in hand, or null.
func get_food() -> FoodData:
	var item := held_item.get_held_item()
	return item.food_data if item else null

## Owning peer. False if the food in hand would do nothing.
func is_useful() -> bool:
	var food := get_food()
	return food != null and (hunger.hunger < hunger.max_hunger or (food.health > 0 and health.health < health.max_health))

## Owning peer. True if holding the key would eat now.
func can_eat() -> bool:
	if parent.is_inventory_open or parent.is_placing or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	return parent.can_swing() and !tool_component.is_busy() and carry.get_target() == null and is_useful()

func _stop() -> void:
	_bites = 0
	_food_item = null
	progress = 0.0
	held_item.stop_eat()

func _request(item: ItemData) -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		_request_eat.rpc_id(1, item.resource_path)
	else:
		_eat(item.food_data)

# Server and singleplayer.
func _eat(food: FoodData) -> void:
	_last_eaten_msec = Time.get_ticks_msec()
	hunger.feed(food.hunger)
	if food.health > 0:
		health.heal(food.health)
	else:
		# Never takes the last health.
		health.apply_damage(mini(-food.health, health.health - 1), HealthComponent.DamageKind.HUNGER)

# Owning peer. The teeth close halfway through each bite of the hold.
func _play_due_bites() -> void:
	var duration := _food_item.food_data.eat_time
	var bite_time := HeldItemComponent.get_bite_time(duration)
	while _bites < HeldItemComponent.EAT_BITES and progress * duration >= HeldItemComponent.EAT_MOVE_TIME + (_bites + 0.5) * bite_time:
		_bites += 1
		_show_bite()
		if !NetworkHandler.using_multiplayer:
			continue
		if multiplayer.is_server():
			_receive_bite.rpc()
		else:
			_relay_bite.rpc_id(1)

# Every peer.
func _show_bite() -> void:
	OneShotSound.play_at(bite_sound, parent, parent.global_position + Vector3.UP * mouth_height)

# Server. The client took the food out of its inventory already, so it gets it
# back when it can't eat. Half the time, because lag can bunch requests.
@rpc("any_peer", "call_remote", "reliable")
func _request_eat(item_path: String) -> void:
	if !multiplayer.is_server() or multiplayer.get_remote_sender_id() != parent.get_multiplayer_authority():
		return
	var item := load(item_path) as ItemData
	if !item or !item.food_data:
		return
	var is_too_soon := Time.get_ticks_msec() - _last_eaten_msec < item.food_data.eat_time * 500.0
	if is_too_soon or !parent.can_use_tools():
		_return_food.rpc_id(multiplayer.get_remote_sender_id(), item_path)
		return
	_eat(item.food_data)

# Owning client.
@rpc("any_peer", "call_remote", "reliable")
func _return_food(item_path: String) -> void:
	if multiplayer.get_remote_sender_id() == 1 and parent.is_local:
		inventory.add_or_drop(load(item_path) as ItemData, 1)

# Server. Plays a client's bite and passes it on.
@rpc("any_peer", "call_remote", "unreliable")
func _relay_bite() -> void:
	var sender := multiplayer.get_remote_sender_id()
	if !multiplayer.is_server() or sender != parent.get_multiplayer_authority():
		return
	_show_bite()
	for id: int in multiplayer.get_peers():
		if id != sender:
			_receive_bite.rpc_id(id)

# Other peers. Only a sound, so a lost packet skips one.
@rpc("any_peer", "call_remote", "unreliable")
func _receive_bite() -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_show_bite()
