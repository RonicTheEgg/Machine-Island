class_name HeadPopupComponent extends Label3D
## What the player said last, in a speech bubble above its name tag. It fades after a while, and
## something new replaces it at once. Every peer, visual only.

@export var overhead: OverheadComponent
## Drawn behind the text and fitted to it. A quad with speech_bubble.gdshader.
@export var bubble: MeshInstance3D
## Space between the text and the edge of the bubble.
@export var bubble_margin: Vector2 = Vector2(0.09, 0.05)
## Height of the bubble's tail, below the text.
@export_range(0.0, 1.0, 0.01, "suffix:m") var tail_height: float = 0.1
## How long a popup stays before it fades, plus a bit for every character.
@export_range(0.5, 30.0, 0.1, "suffix:s") var show_time: float = 4.0
@export_range(0.0, 1.0, 0.01, "suffix:s") var time_per_character: float = 0.04
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade_time: float = 0.8
## Longer messages are cut off here; the chat has all of it.
@export_range(10, 200) var max_characters: int = 90

var _tween: Tween = null

func _ready() -> void:
	visible = false
	if !overhead or !bubble:
		push_error("head popup component is missing a reference")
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
	_fit_bubble()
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
	bubble.set_instance_shader_parameter(&"opacity", opacity)

# The text stands on this node's position and grows upwards, so the bubble does too.
func _fit_bubble() -> void:
	var text_size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size) * pixel_size
	var size := text_size + bubble_margin * 2.0 + Vector2(0.0, tail_height)
	size.x = maxf(size.x, tail_height * 4.0)
	var quad := bubble.mesh as QuadMesh
	quad.size = size
	quad.center_offset = Vector3(0.0, size.y * 0.5 - bubble_margin.y - tail_height, 0.0)
	bubble.set_instance_shader_parameter(&"size", size)

func _on_message_received(sender: PlayerInfo, new_text: String) -> void:
	if sender.id == overhead.parent.name.to_int():
		show_text(new_text)
