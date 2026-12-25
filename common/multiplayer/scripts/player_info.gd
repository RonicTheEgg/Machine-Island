class_name PlayerInfo extends RefCounted
## What every peer knows about one player in the session. PlayerRoster owns these.

## The peer id. 1 is the host, and the player in singleplayer.
var id: int = 0
var player_name: String = ""
var color_index: int = 0
## May run commands. The host promotes players for the session.
var is_operator: bool = false

func is_host() -> bool:
	return id == 1

func can_run_commands() -> bool:
	return is_host() or is_operator

func get_color() -> Color:
	return PlayerProfile.COLORS[PlayerProfile.clean_color(color_index)]

func to_row() -> Array:
	return [id, player_name, color_index, is_operator]

## null if the row doesn't look right.
static func from_row(row: Array) -> PlayerInfo:
	if row.size() != 4 or not row[0] is int or not row[1] is String or not row[2] is int or not row[3] is bool:
		return null
	var info := PlayerInfo.new()
	info.id = row[0]
	info.player_name = row[1]
	info.color_index = row[2]
	info.is_operator = row[3]
	return info
