class_name PlayerListRow extends HBoxContainer
## One player in the PlayerList.

@onready var role_label: Label = %RoleLabel
@onready var name_label: Label = %NameLabel

func show_player(info: PlayerInfo) -> void:
	name_label.text = info.player_name
	name_label.modulate = info.get_color()
	role_label.text = "HOST" if info.is_host() else "OP"
	role_label.visible = info.can_run_commands()
