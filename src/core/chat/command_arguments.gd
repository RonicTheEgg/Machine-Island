class_name CommandArguments extends RefCounted
## The words after a command, taken one by one from the front. Server only.

var caller: PlayerInfo = null

var _words: PackedStringArray = []
var _roster: PlayerRoster = null

func _init(new_caller: PlayerInfo, text: String, roster: PlayerRoster) -> void:
	caller = new_caller
	_words = text.split(" ", false)
	_roster = roster

func is_empty() -> bool:
	return _words.is_empty()

func get_count() -> int:
	return _words.size()

## The next word without taking it, or an empty text.
func peek(index: int = 0) -> String:
	return _words[index].to_lower() if index < _words.size() else ""

func take_word() -> String:
	var word := peek()
	if !_words.is_empty():
		_words.remove_at(0)
	return word

## Everything that is left.
func take_rest() -> String:
	var rest := " ".join(_words)
	_words.clear()
	return rest

## A whole number from 1 to maximum, or fallback if the next word is none.
func take_number(fallback: int, maximum: int) -> int:
	return clampi(take_word().to_int(), 1, maximum) if peek().is_valid_int() else fallback

## 1 for on, 0 for off, -1 for anything else.
func take_switch() -> int:
	return ["off", "on"].find(take_word())

## The next player, or null. Names can have spaces, so the longest name that fits
## wins. "me" is the caller, and the beginning of a name is enough.
func take_player() -> PlayerInfo:
	if peek() == "me":
		take_word()
		return caller
	for count: int in range(_words.size(), 0, -1):
		var info := _roster.find_by_name(" ".join(_words.slice(0, count)))
		if info:
			_words = _words.slice(count)
			return info
	var found := _roster.find_by_beginning(peek()) if !is_empty() else null
	if found:
		take_word()
	return found

## Like take_player(), but "all" means everyone and nothing means the caller.
## Empty if nobody has the name.
func take_players() -> Array[PlayerInfo]:
	if is_empty():
		return [caller]
	if peek() == "all":
		take_word()
		return _roster.get_players()
	var info := take_player()
	var players: Array[PlayerInfo] = []
	if info:
		players.append(info)
	return players
