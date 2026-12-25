class_name ChatLine extends RichTextLabel
## One line in the chat. Fades after a while, unless the chat is open.

@export_range(1.0, 60.0, 0.5, "suffix:s") var show_time: float = 8.0
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade_time: float = 1.0
@export var notice_color: Color = Color("c8ccd2")

## Set by ChatBox while the chat is open.
var is_kept: bool = false

var _age: float = 0.0

func _process(delta: float) -> void:
	_age += delta
	modulate.a = 1.0 if is_kept else clampf((show_time + fade_time - _age) / maxf(fade_time, 0.01), 0.0, 1.0)

# add_text() doesn't read tags, so a message can't change how the chat looks.
func set_message(sender: PlayerInfo, message: String) -> void:
	clear()
	push_color(sender.get_color())
	add_text(sender.player_name + ": ")
	pop()
	add_text(message)

func set_notice(message: String) -> void:
	clear()
	push_color(notice_color)
	add_text(message)
	pop()
