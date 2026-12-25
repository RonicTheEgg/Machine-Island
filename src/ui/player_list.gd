class_name PlayerList extends Control
## Who is in the session, in the top right corner under the day, with a label for
## the host and operators. Multiplayer only. Runs on each peer for itself; the
## names come from PlayerRoster.

@export var row_scene: PackedScene

var _roster: PlayerRoster = null

@onready var rows: VBoxContainer = %Rows

func _ready() -> void:
	visible = false
	if NetworkHandler.using_multiplayer:
		Events.local_player_ready.connect(_on_local_player_ready)

func _on_local_player_ready(_player: Player) -> void:
	if _roster == null:
		_roster = PlayerRoster.find_for(self)
		if _roster == null:
			return
		_roster.changed.connect(_refresh)
	_refresh()
	visible = true

func _refresh() -> void:
	var players := _roster.get_players()
	while rows.get_child_count() < players.size():
		rows.add_child(row_scene.instantiate())
	for i: int in rows.get_child_count():
		var row := rows.get_child(i) as PlayerListRow
		row.visible = i < players.size()
		if row.visible:
			row.show_player(players[i])
