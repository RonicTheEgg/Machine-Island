class_name PlayerProfile extends Resource
## Who the player on this computer is: the name and color picked in the main menu,
## and an id for this install. Saved by the Settings autoload. PlayerRoster sends
## it to the host.

const MAX_NAME_LENGTH: int = 16
## The colors a player can pick. No red, because a knocked player's name tag is red.
## Add new ones at the end; peers only send the index.
const COLORS: Array[Color] = [
	Color("ffffff"), Color("ffd34d"), Color("ff9a3d"), Color("ff8fc7"), Color("c79bff"),
	Color("7fa8ff"), Color("5fd6ff"), Color("4fe3b5"), Color("8be05a"), Color("c9a27a"),
]

@export var player_name: String = ""
@export var color_index: int = 0
## Random, made once per install. Only the host sees it, to recognise a banned
## player who joins again.
@export var install_id: String = ""

## Writes every value into a config file section.
func save_to(config: ConfigFile, section: String) -> void:
	config.set_value(section, "player_name", player_name)
	config.set_value(section, "color_index", color_index)
	config.set_value(section, "install_id", install_id)

## Reads what a config file section has and makes up the rest. That is kept once the
## main menu saves, before the first session starts.
func load_from(config: ConfigFile, section: String) -> void:
	player_name = clean_name(str(config.get_value(section, "player_name", "")))
	color_index = clean_color(int(config.get_value(section, "color_index", randi() % COLORS.size())))
	install_id = str(config.get_value(section, "install_id", ""))
	if install_id.is_empty():
		install_id = Crypto.new().generate_random_bytes(16).hex_encode()

func get_color() -> Color:
	return COLORS[clean_color(color_index)]

## A name without line breaks, invisible characters or doubled spaces, and not too
## long. Empty if nothing is left.
static func clean_name(text: String) -> String:
	return clean_text(text, MAX_NAME_LENGTH)

## The same for any text a player typed.
static func clean_text(text: String, max_length: int) -> String:
	var cleaned := ""
	var was_space := true
	for character: String in text:
		var code := character.unicode_at(0)
		# Control characters, and marks that are invisible or turn the text around.
		if code < 32 or (code >= 127 and code < 160) or (code >= 0x200B and code <= 0x200F) \
				or (code >= 0x2028 and code <= 0x202E) or (code >= 0x2060 and code <= 0x2069) or code == 0xFEFF:
			continue
		var is_space := character == " " or code == 0xA0
		if is_space and was_space:
			continue
		was_space = is_space
		cleaned += " " if is_space else character
	return cleaned.left(max_length).strip_edges()

static func clean_color(index: int) -> int:
	return index if index >= 0 and index < COLORS.size() else 0
