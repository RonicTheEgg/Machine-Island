class_name ChatCommands extends Node
## Knows every chat command, checks who may use it and runs it. The nodes under it
## add the commands. Server and singleplayer only.

## Something everyone should read in the chat.
signal announced(text: String)

const NO_PLAYER: String = "No player with that name. /list shows everyone."
## Returned by a command that already told everyone, the caller included.
const ANNOUNCED: String = "announced"

@export var chat: ChatSystem

var _commands: Dictionary[String, ChatCommand] = {}

func _ready() -> void:
	if !chat:
		push_error("chat commands have no chat")
		return
	add(ChatCommand.new("help", "[command]", "Shows the commands", _help, ChatCommand.Access.EVERYONE))
	add(ChatCommand.new("list", "", "Shows who is playing", _list, ChatCommand.Access.EVERYONE))

func add(command: ChatCommand) -> void:
	if _commands.has(command.name):
		push_error("chat command /%s exists twice" % command.name)
	_commands[command.name] = command

## Runs a line without its slash. Returns the answer for the caller,
## empty if there is none.
func run(caller: PlayerInfo, line: String) -> String:
	var command_name := line.get_slice(" ", 0).to_lower()
	var command: ChatCommand = _commands.get(command_name)
	if command == null:
		return "There is no command /%s. Try /help." % command_name
	if !command.is_allowed_for(caller):
		return "Only the host can use /%s." % command_name if command.access == ChatCommand.Access.HOST \
				else "Only the host and operators can use /%s." % command_name
	var answer: String = command.action.call(CommandArguments.new(caller, line.substr(command_name.length()), chat.roster))
	if answer == ANNOUNCED:
		return ""
	return answer if !answer.is_empty() else "Usage: %s" % command.get_usage()

func _help(arguments: CommandArguments) -> String:
	if !arguments.is_empty():
		var command: ChatCommand = _commands.get(arguments.take_word().trim_prefix("/"))
		return "%s: %s" % [command.get_usage(), command.description] if command else "There is no such command."
	var names: Array[String] = []
	for command: ChatCommand in _commands.values():
		if command.is_allowed_for(arguments.caller):
			names.append("/" + command.name)
	names.sort()
	return "Commands: %s. /help <command> tells more." % ", ".join(names)

func _list(_arguments: CommandArguments) -> String:
	var names: Array[String] = []
	for info: PlayerInfo in chat.roster.get_players():
		names.append(info.player_name + (" [host]" if info.is_host() else " [op]" if info.is_operator else ""))
	return "Players (%d): %s" % [names.size(), ", ".join(names)]
