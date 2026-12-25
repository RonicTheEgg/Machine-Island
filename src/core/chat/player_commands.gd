class_name PlayerCommands extends Node
## Chat commands that do something to players: give, heal, tp, kill, god and fling.
## Server and singleplayer only; everything goes through the same components the
## game uses.

const ITEM_FOLDER: String = "res://src/resources/item_definitions/"
const MAX_GIVE: int = 640
## A fall from the top hurts like any other.
const FLING_SPEED: float = 30.0

@export var commands: ChatCommands

# By file name, like raw_fish.
var _items: Dictionary[String, ItemData] = {}

func _ready() -> void:
	if !commands:
		push_error("player commands have no chat commands")
		return
	commands.add(ChatCommand.new("give", "[player|all] <item> [amount]", "Puts items into an inventory", _give))
	commands.add(ChatCommand.new("heal", "[player|all]", "Full health and hunger, and back on their feet", _heal))
	commands.add(ChatCommand.new("tp", "[player|all] <to player>", "Moves you or someone else to a player", _teleport))
	commands.add(ChatCommand.new("kill", "[player|all]", "Kills at once, without a knock", _kill))
	commands.add(ChatCommand.new("god", "[player]", "Flying and no harm, on or off", _god, ChatCommand.Access.HOST))
	commands.add(ChatCommand.new("fling", "<player|all>", "Flings a player high into the air", _fling))

func _give(arguments: CommandArguments) -> String:
	if arguments.is_empty():
		return ""
	_load_items()
	# The player can be left out, so an item in front means the caller.
	var targets: Array[PlayerInfo] = [arguments.caller]
	var starts_with_item := _items.has(arguments.peek()) and (arguments.get_count() == 1 or arguments.peek(1).is_valid_int())
	if !starts_with_item and arguments.get_count() > 1:
		targets = arguments.take_players()
		if targets.is_empty():
			return ChatCommands.NO_PLAYER
	var item: ItemData = _items.get(arguments.take_word())
	if item == null:
		var names := _items.keys()
		names.sort()
		return "Items: %s" % ", ".join(names)
	var amount := arguments.take_number(1, MAX_GIVE)
	return _for_each(targets, func(_info: PlayerInfo, body: Player) -> String:
		var inventory := InventoryComponent.find_in(body)
		if inventory == null or body.is_dead:
			return ""
		var left := inventory.add_item(item, amount)
		return "got %d %s%s" % [amount - left, item.item_name, ", the rest didn't fit" if left > 0 else ""])

func _heal(arguments: CommandArguments) -> String:
	return _for_each(arguments.take_players(), func(_info: PlayerInfo, body: Player) -> String:
		var health := HealthComponent.find_in(body)
		var knock := KnockComponent.find_in(body)
		var hunger := HungerComponent.find_in(body)
		if health == null or body.is_dead:
			return ""
		if knock and knock.is_down():
			knock.set_carrier(null)
			knock.revive()
		health.heal(health.max_health)
		if hunger:
			hunger.restore()
		return "healed")

func _teleport(arguments: CommandArguments) -> String:
	if arguments.is_empty():
		return ""
	var targets := arguments.take_players()
	if targets.is_empty():
		return ChatCommands.NO_PLAYER
	var goal: PlayerInfo = null
	if arguments.is_empty():
		# Only one name: the caller goes there.
		if targets.size() != 1:
			return ""
		goal = targets[0]
		targets = [arguments.caller]
	else:
		goal = arguments.take_player()
	var goal_body := commands.chat.roster.get_body(goal.id) if goal else null
	if goal_body == null:
		return ChatCommands.NO_PLAYER
	return _for_each(targets, func(info: PlayerInfo, body: Player) -> String:
		var mover := ForcedMoveComponent.find_in(body)
		if mover == null or body.is_dead or info == goal:
			return ""
		# In a circle, so they don't end up inside each other.
		var angle := float(info.id % 8) * TAU / 8.0
		mover.teleport(goal_body.global_position + Vector3(cos(angle) * 1.5, 0.3, sin(angle) * 1.5))
		return "moved to %s" % goal.player_name)

func _kill(arguments: CommandArguments) -> String:
	return _for_each(arguments.take_players(), func(_info: PlayerInfo, body: Player) -> String:
		var health := HealthComponent.find_in(body)
		var death := DeathComponent.find_in(body)
		var knock := KnockComponent.find_in(body)
		if health == null or death == null or body.is_dead:
			return ""
		var god := GodModeComponent.find_in(body)
		if god:
			god.set_enabled(false)
		# At 0 health there is nothing left to take, only the bleed.
		if knock and knock.is_down():
			knock.bleed_out()
		else:
			death.kill()
		return "killed")

func _god(arguments: CommandArguments) -> String:
	return _for_each(arguments.take_players(), func(_info: PlayerInfo, body: Player) -> String:
		var god := GodModeComponent.find_in(body)
		if god == null or body.is_dead:
			return ""
		god.set_enabled(!body.is_god)
		return "god mode on: jump goes up, crouch down" if body.is_god else "god mode off")

func _fling(arguments: CommandArguments) -> String:
	if arguments.is_empty():
		return ""
	return _for_each(arguments.take_players(), func(_info: PlayerInfo, body: Player) -> String:
		var mover := ForcedMoveComponent.find_in(body)
		if mover == null or body.is_dead or body.is_god:
			return ""
		mover.fling(Vector3.UP * FLING_SPEED)
		return "flung")

# Calls action(info, body) for everyone and puts the answers together. An empty
# answer means it couldn't be done.
func _for_each(targets: Array[PlayerInfo], action: Callable) -> String:
	if targets.is_empty():
		return ChatCommands.NO_PLAYER
	var answers: Array[String] = []
	for info: PlayerInfo in targets:
		var body := commands.chat.roster.get_body(info.id)
		var answer: String = action.call(info, body) if body else ""
		answers.append("%s: %s" % [info.player_name, answer if !answer.is_empty() else "not possible now"])
	return "\n".join(answers)

func _load_items() -> void:
	if !_items.is_empty():
		return
	for file: String in ResourceLoader.list_directory(ITEM_FOLDER):
		if file.get_extension() != "tres":
			continue
		var item := load(ITEM_FOLDER + file) as ItemData
		# Bare hands are an item too, but can't exist in the world.
		if item and !item.world_scene_path.is_empty():
			_items[file.get_basename()] = item
