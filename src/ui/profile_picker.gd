class_name ProfilePicker extends VBoxContainer
## The name field and color buttons in the main menu. Writes into Settings.player;
## call save() before hosting or joining. Each peer, for itself only.

const _BUTTON_SIZE: Vector2 = Vector2(34, 34)

@onready var name_edit: LineEdit = %NameEdit
@onready var colors: HBoxContainer = %Colors

func _ready() -> void:
	name_edit.max_length = PlayerProfile.MAX_NAME_LENGTH
	name_edit.text = Settings.player.player_name
	var group := ButtonGroup.new()
	for i: int in PlayerProfile.COLORS.size():
		var button := Button.new()
		button.custom_minimum_size = _BUTTON_SIZE
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = i == Settings.player.color_index
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, _make_box(PlayerProfile.COLORS[i], state))
		button.pressed.connect(_on_color_pressed.bind(i))
		colors.add_child(button)
	_show_color()

func save() -> void:
	Settings.player.player_name = PlayerProfile.clean_name(name_edit.text)
	name_edit.text = Settings.player.player_name
	Settings.save()

func _on_color_pressed(index: int) -> void:
	Settings.player.color_index = index
	_show_color()

# The name shows what others will see.
func _show_color() -> void:
	name_edit.add_theme_color_override("font_color", Settings.player.get_color())

func _make_box(color: Color, state: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color if state != "normal" else color.darkened(0.15)
	box.set_corner_radius_all(8)
	box.border_color = Color.WHITE if state == "hover" else Color.BLACK
	box.set_border_width_all(4 if state.contains("pressed") else 2 if state == "hover" else 0)
	return box
