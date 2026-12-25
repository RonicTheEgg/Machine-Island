class_name ChatCommand extends RefCounted
## One command of the chat. The command nodes under ChatCommands make them.

enum Access {
	EVERYONE,
	## The host and the players it promoted.
	OPERATORS,
	HOST,
}

var name: String = ""
## What comes after the name, like "<player> [amount]".
var usage: String = ""
var description: String = ""
var access: Access = Access.OPERATORS
## Takes CommandArguments and returns the answer for the caller. An empty answer
## shows the usage.
var action: Callable

func _init(new_name: String, new_usage: String, new_description: String, new_action: Callable, new_access: Access = Access.OPERATORS) -> void:
	name = new_name
	usage = new_usage
	description = new_description
	action = new_action
	access = new_access

func is_allowed_for(caller: PlayerInfo) -> bool:
	match access:
		Access.EVERYONE:
			return true
		Access.HOST:
			return caller.is_host()
	return caller.can_run_commands()

func get_usage() -> String:
	return ("/%s %s" % [name, usage]).strip_edges()
