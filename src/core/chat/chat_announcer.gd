class_name ChatAnnouncer extends Node
## Tells everyone in the chat who joined, left, was knocked down or died.
## Server only, and only in multiplayer.

@export var chat: ChatSystem

func _ready() -> void:
	if !chat:
		push_error("chat announcer has no chat")
		return
	if !NetworkHandler.using_multiplayer:
		return
	# The parent's references are set, but it is ready after this node.
	chat.roster.player_joined.connect(_on_player_joined)
	chat.roster.player_left.connect(_on_player_left)
	chat.roster.entity_root.child_entered_tree.connect(_on_entity_entered)

func _on_player_joined(info: PlayerInfo) -> void:
	chat.announce("%s joined the game" % info.player_name)

# The command that removed a player says so itself.
func _on_player_left(info: PlayerInfo, was_removed: bool) -> void:
	if !was_removed:
		chat.announce("%s left the game" % info.player_name)

func _on_entity_entered(node: Node) -> void:
	var player := node as Player
	if player == null or !multiplayer.is_server():
		return
	var knock := KnockComponent.find_in(player)
	var death := DeathComponent.find_in(player)
	if knock:
		knock.state_changed.connect(_on_knock_changed.bind(player))
	if death:
		death.died.connect(_on_died.bind(player))

func _on_knock_changed(state: KnockComponent.State, player: Player) -> void:
	if state == KnockComponent.State.DOWN:
		_announce_player(player, "%s was knocked down")

func _on_died(_drops_items: bool, player: Player) -> void:
	_announce_player(player, "%s died")

func _announce_player(player: Player, text: String) -> void:
	var info := chat.roster.get_info(player.name.to_int())
	if info:
		chat.announce(text % info.player_name)
