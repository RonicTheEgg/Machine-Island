class_name ModerationCommands extends Node
## Chat commands for keeping order: kick, ban, unban, op and deop. Server only.

@export var commands: ChatCommands

func _ready() -> void:
	if !commands:
		push_error("moderation commands have no chat commands")
		return
	if !NetworkHandler.using_multiplayer:
		return
	commands.add(ChatCommand.new("kick", "<player>", "Throws a player out. They can join again", _kick))
	commands.add(ChatCommand.new("ban", "<player>", "Throws a player out until the room closes", _ban))
	commands.add(ChatCommand.new("unban", "<player>", "Lets a banned player join again", _unban))
	commands.add(ChatCommand.new("op", "<player>", "Lets a player use commands", _op, ChatCommand.Access.HOST))
	commands.add(ChatCommand.new("deop", "<player>", "Takes the commands away again", _deop, ChatCommand.Access.HOST))

func _kick(arguments: CommandArguments) -> String:
	if arguments.is_empty():
		return ""
	var target := arguments.take_player()
	var refusal := _get_refusal(arguments.caller, target)
	if !refusal.is_empty():
		return refusal
	commands.chat.roster.kick(target.id)
	commands.announced.emit("%s was kicked" % target.player_name)
	return ChatCommands.ANNOUNCED

func _ban(arguments: CommandArguments) -> String:
	if arguments.is_empty():
		return ""
	var target := arguments.take_player()
	var refusal := _get_refusal(arguments.caller, target)
	if !refusal.is_empty():
		return refusal
	commands.chat.roster.ban(target.id)
	commands.announced.emit("%s was banned" % target.player_name)
	return ChatCommands.ANNOUNCED

func _unban(arguments: CommandArguments) -> String:
	var banned := commands.chat.roster.get_banned_names()
	if banned.is_empty():
		return "Nobody is banned."
	var unbanned := commands.chat.roster.unban(arguments.take_rest())
	return "Unbanned %s." % unbanned if !unbanned.is_empty() else "Banned players: %s" % ", ".join(banned)

func _op(arguments: CommandArguments) -> String:
	return _set_operator(arguments, true)

func _deop(arguments: CommandArguments) -> String:
	return _set_operator(arguments, false)

func _set_operator(arguments: CommandArguments, is_operator: bool) -> String:
	if arguments.is_empty():
		return ""
	var target := arguments.take_player()
	if target == null:
		return ChatCommands.NO_PLAYER
	if target.is_host():
		return "The host can always use commands."
	if target.is_operator == is_operator:
		return "%s is %s an operator." % [target.player_name, "already" if is_operator else "not"]
	commands.chat.roster.set_operator(target.id, is_operator)
	commands.announced.emit("%s %s use commands" % [target.player_name, "can now" if is_operator else "can no longer"])
	return ChatCommands.ANNOUNCED

# Empty if the caller may throw the target out.
func _get_refusal(caller: PlayerInfo, target: PlayerInfo) -> String:
	if target == null:
		return ChatCommands.NO_PLAYER
	if target.is_host():
		return "The host can't be thrown out."
	if target.is_operator and !caller.is_host():
		return "Only the host can throw out an operator."
	return ""
