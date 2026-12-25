class_name HeadPopupComponent extends Label3D
## What the player said last, above its name tag. It fades after a while, and
## something new replaces it at once. Every peer, visual only.

@export var overhead: OverheadComponent
## How long a popup stays before it fades, plus a bit for every character.
@export_range(0.5, 30.0, 0.1, "suffix:s") var show_time: float = 4.0
@export_range(0.0, 1.0, 0.01, "suffix:s") var time_per_character: float = 0.04
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade_time: float = 0.8
## Longer messages are cut off here; the chat has all of it.
@export_range(10, 200) var max_characters: int = 90

var _tween: Tween = null

@onready var _outline_color: Color = outline_modulate

func _ready() -> void:
	visible = false
	if !overhead:
		push_error("head popup component has no overhead component")
		return
	if !overhead.is_used():
		return
	var chat := ChatSystem.find_for(self)
	if chat:
		chat.message_received.connect(_on_message_received)

static func find_in(node: Node) -> HeadPopupComponent:
	return ComponentFinder.find(node, HeadPopupComponent) as HeadPopupComponent

## Every peer. Shows a text and takes away what was there.
func show_text(new_text: String) -> void:
	text = new_text if new_text.length() <= max_characters else new_text.left(max_characters).strip_edges() + "..."
	if _tween:
		_tween.kill()
	_set_opacity(1.0)
	visible = true
	_tween = create_tween()
	_tween.tween_interval(show_time + text.length() * time_per_character)
	_tween.tween_method(_set_opacity, 1.0, 0.0, fade_time)
	_tween.tween_callback(hide)

func _set_opacity(opacity: float) -> void:
	modulate.a = opacity
	outline_modulate.a = _outline_color.a * opacity

func _on_message_received(sender: PlayerInfo, new_text: String) -> void:
	if sender.id == overhead.parent.name.to_int():
		show_text(new_text)
