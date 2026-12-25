class_name WorldCommands extends Node
## Chat commands for the clock, the host's rules and the zombies. Server and
## singleplayer only.

@export var commands: ChatCommands

func _ready() -> void:
	if !commands:
		push_error("world commands have no chat commands")
		return
	commands.add(ChatCommand.new("time", "<day|noon|night|midnight>", "Moves the clock on to that time", _time))
	commands.add(ChatCommand.new("day", "<number>", "Goes to the sunrise of that day", _day))
	commands.add(ChatCommand.new("friendlyfire", "<on|off>", "Players can hurt each other", _friendly_fire))
	commands.add(ChatCommand.new("keepinventory", "<on|off>", "Players keep their items when they die", _keep_inventory))
	commands.add(ChatCommand.new("spawn", "zombie [amount]", "Brings zombies out of the ground near you", _spawn))
	commands.add(ChatCommand.new("killall", "zombies", "Kills every zombie", _kill_all))

func _time(arguments: CommandArguments) -> String:
	var clock := DayNightComponent.find_for(self)
	if clock == null:
		return "This level has no clock."
	var since_sunrise := 0.0
	var wanted := arguments.take_word()
	match wanted:
		"day":
			since_sunrise = clock.start_time if clock.start_time < clock.day_length else 0.0
		"noon":
			since_sunrise = clock.day_length * 0.5
		"night":
			since_sunrise = clock.day_length + 1.0
		"midnight":
			since_sunrise = clock.day_length + clock.night_length * 0.5
		_:
			return ""
	# Always forward, so a night never happens twice.
	var cycle := clock.day_length + clock.night_length
	var time := (clock.get_day() - 1) * cycle + since_sunrise
	clock.set_time(time if time > clock.get_time() else time + cycle)
	return "It is %s, day %d." % [wanted, clock.get_day()]

func _day(arguments: CommandArguments) -> String:
	var clock := DayNightComponent.find_for(self)
	if clock == null:
		return "This level has no clock."
	var day := arguments.take_number(0, 9999)
	if day == 0:
		return ""
	clock.set_time((day - 1) * (clock.day_length + clock.night_length))
	return "It is the morning of day %d." % day

func _friendly_fire(arguments: CommandArguments) -> String:
	var switch := arguments.take_switch()
	if switch < 0:
		return ""
	commands.chat.rules.friendly_fire = switch == 1
	commands.announced.emit("Friendly fire is %s" % ("on" if switch == 1 else "off"))
	return ChatCommands.ANNOUNCED

func _keep_inventory(arguments: CommandArguments) -> String:
	var switch := arguments.take_switch()
	if switch < 0:
		return ""
	commands.chat.rules.keep_inventory = switch == 1
	commands.announced.emit("Keep inventory is %s" % ("on" if switch == 1 else "off"))
	return ChatCommands.ANNOUNCED

# Never more than the spawner's own limit, for the relay's bandwidth.
func _spawn(arguments: CommandArguments) -> String:
	if not arguments.take_word() in ["zombie", "zombies"]:
		return ""
	var body := commands.chat.roster.get_body(arguments.caller.id)
	if body == null:
		return "You are not in the world yet."
	var spawner := commands.chat.zombie_spawner
	var room := spawner.total_cap - spawner.count_zombies()
	if room <= 0:
		return "There are already %d zombies, the most there can be." % spawner.total_cap
	var spawned := 0
	for i: int in mini(arguments.take_number(1, spawner.total_cap), room):
		if spawner.spawn_near(body):
			spawned += 1
	if spawned == 0:
		return "Found no place for a zombie near you."
	var clock := DayNightComponent.find_for(self)
	var is_day := clock != null and !clock.is_night()
	return "Spawned %d zombie%s near you.%s" % [spawned, "" if spawned == 1 else "s", " By day they soon burrow again." if is_day else ""]

func _kill_all(arguments: CommandArguments) -> String:
	if not arguments.take_word() in ["zombie", "zombies"]:
		return ""
	var killed := 0
	for node: Node in commands.chat.entity_spawner.get_entity_root().get_children():
		var zombie := node as Zombie
		var health := HealthComponent.find_in(zombie) if zombie and !zombie.is_dead else null
		if health:
			health.apply_damage(health.health)
			killed += 1
	return "Killed %d zombie%s." % [killed, "" if killed == 1 else "s"]
