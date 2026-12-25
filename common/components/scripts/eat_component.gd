class_name EatComponent extends Node
## Eats or drinks the food in hand while the block key is held.
## Owning peer: reads the key and runs the hold. Server: takes the food out of the
## inventory and applies what it does. Every peer hears the bites: one unreliable
## RPC each, through the server.

@export var parent: Player
@export var inventory: InventoryComponent
@export var inventory_sync: InventorySyncComponent
@export var held_item: HeldItemComponent
@export var tool_component: ToolComponent
@export var health: HealthComponent
## Health that arrives bit by bit, like from potions.
@export var heal_over_time: HealOverTimeComponent
@export var hunger: HungerComponent
## For food that does something for a while.
@export var effects: StatusEffectComponent
## The same key carries knocked players, which goes first.
@export var carry: CarryComponent
## Played with every bite, on every peer. Optional.
@export var bite_sound: SoundData
## The same for drinks, with every gulp. Optional.
@export var drink_sound: SoundData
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
	if !parent or !inventory or !inventory_sync or !held_item or !tool_component or !health or !heal_over_time or !hunger or !effects or !carry:
		push_error("eat component is missing a reference")
		return
	inventory_sync.register(&"eat", [TYPE_INT], _predict_eat, _perform_eat)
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
			held_item.play_eat(item.food_data.eat_time, item.food_data.is_drink)
		return
	if item != _food_item or !Input.is_action_pressed("block") or !can_eat():
		_stop()
		return
	progress += delta / _food_item.food_data.eat_time
	_play_due_bites()
	if progress >= 1.0:
		_stop()
		inventory_sync.request(&"eat", [inventory.selected_hotbar_index])

static func find_in(node: Node) -> EatComponent:
	return ComponentFinder.find(node, EatComponent) as EatComponent

## Owning peer. The food in hand, or null.
func get_food() -> FoodData:
	var item := held_item.get_held_item()
	return item.food_data if item else null

## Owning peer. False if the food in hand would do nothing.
func is_useful() -> bool:
	var food := get_food()
	return food != null and (!food.random_effects.is_empty() or (food.hunger > 0 and hunger.hunger < hunger.max_hunger) or (food.health > 0 and health.health < health.max_health))

## Owning peer. True if holding the key would eat now.
func can_eat() -> bool:
	if parent.is_inventory_open or parent.is_placing or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	return parent.can_swing() and !tool_component.is_busy() and carry.get_target() == null and is_useful()

## Owning peer. What the reticle says about the food in hand.
func get_prompt() -> String:
	var food := get_food()
	return "Hold to drink" if food and food.is_drink else "Hold to eat"

func _stop() -> void:
	_bites = 0
	_food_item = null
	progress = 0.0
	held_item.stop_eat()

func _predict_eat(slot: int) -> bool:
	return inventory.remove_at(slot)

# Server and singleplayer. Half the time, because lag can bunch requests.
func _perform_eat(slot: int) -> bool:
	var item := inventory.get_item_at(slot)
	if item == null or item.food_data == null or !parent.can_use_tools():
		return false
	if Time.get_ticks_msec() - _last_eaten_msec < item.food_data.eat_time * 500.0:
		return false
	inventory.remove_at(slot)
	_eat(item.food_data)
	return true

# Server and singleplayer.
func _eat(food: FoodData) -> void:
	_last_eaten_msec = Time.get_ticks_msec()
	hunger.feed(food.hunger)
	if food.health > 0 and food.heal_time > 0.0:
		heal_over_time.add(food.health, food.heal_time)
	elif food.health > 0:
		health.heal(food.health)
	else:
		# Never takes the last health.
		health.apply_damage(mini(-food.health, health.health - 1), HealthComponent.DamageKind.HUNGER)
	if !food.random_effects.is_empty():
		effects.add(food.random_effects.pick_random())

# Owning peer. The teeth close halfway through each bite of the hold.
func _play_due_bites() -> void:
	var duration := _food_item.food_data.eat_time
	var is_drink := _food_item.food_data.is_drink
	var bite_time := HeldItemComponent.get_bite_time(duration)
	while _bites < HeldItemComponent.EAT_BITES and progress * duration >= HeldItemComponent.EAT_MOVE_TIME + (_bites + 0.5) * bite_time:
		_bites += 1
		_show_bite(is_drink)
		if !NetworkHandler.using_multiplayer:
			continue
		if multiplayer.is_server():
			_receive_bite.rpc(is_drink)
		else:
			_relay_bite.rpc_id(1, is_drink)

# Every peer.
func _show_bite(is_drink: bool) -> void:
	OneShotSound.play_at(drink_sound if is_drink else bite_sound, parent, parent.global_position + Vector3.UP * mouth_height)

# Server. Plays a client's bite and passes it on.
@rpc("any_peer", "call_remote", "unreliable")
func _relay_bite(is_drink: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if !multiplayer.is_server() or sender != parent.get_multiplayer_authority():
		return
	_show_bite(is_drink)
	for id: int in multiplayer.get_peers():
		if id != sender:
			_receive_bite.rpc_id(id, is_drink)

# Other peers. Only a sound, so a lost packet skips one.
@rpc("any_peer", "call_remote", "unreliable")
func _receive_bite(is_drink: bool) -> void:
	if multiplayer.get_remote_sender_id() == 1:
		_show_bite(is_drink)
