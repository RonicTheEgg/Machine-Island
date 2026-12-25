class_name ChatBox extends Control
## The chat in the bottom left corner. The chat key opens it, Enter sends and
## closes, Escape closes. Runs on each peer for its own player only; ChatSystem
## carries the messages.

@export var line_scene: PackedScene
@export_range(10, 500) var max_lines: int = 100

var _player: Player = null
var _chat: ChatSystem = null
var _is_open: bool = false
var _is_paused: bool = false
# The key that opened the chat is still down. Its repeats would be typed.
var _is_key_held: bool = false

@onready var background: Panel = %Background
@onready var scroll: ScrollContainer = %Scroll
@onready var lines: VBoxContainer = %Lines
@onready var line_edit: LineEdit = %LineEdit

func _ready() -> void:
	line_edit.max_length = ChatSystem.MAX_LENGTH
	line_edit.text_submitted.connect(_on_text_submitted)
	line_edit.focus_exited.connect(_on_focus_exited)
	scroll.get_v_scroll_bar().changed.connect(_scroll_down)
	_show_open(false)
	Events.local_player_ready.connect(_on_local_player_ready)
	Events.local_player_respawned.connect(_close.bind(false))
	Events.pause_toggled.connect(_on_pause_toggled)

# Before the text field and everything else, so these keys do nothing more.
func _input(event: InputEvent) -> void:
	if !_is_open or not event is InputEventKey:
		return
	var is_chat_key := event.is_action("chat")
	if is_chat_key and !event.is_pressed():
		_is_key_held = false
	elif event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()
	elif event.is_action("inventory") or (is_chat_key and _is_key_held and event.is_echo()):
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("chat") and _can_open():
		_open()
		get_viewport().set_input_as_handled()

func _can_open() -> bool:
	return !_is_open and !_is_paused and is_instance_valid(_player) and !_player.is_inventory_open

func _open() -> void:
	_is_key_held = true
	_show_open(true)
	line_edit.clear()
	line_edit.edit()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Events.chat_toggled.emit(true)

func _close(takes_mouse: bool = true) -> void:
	if !_is_open:
		return
	_show_open(false)
	line_edit.unedit()
	line_edit.release_focus()
	# The death screen needs the mouse.
	if takes_mouse and is_instance_valid(_player) and !_player.is_dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.chat_toggled.emit(false)

func _show_open(is_open: bool) -> void:
	_is_open = is_open
	background.visible = is_open
	line_edit.visible = is_open
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS if is_open else Control.MOUSE_FILTER_IGNORE
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if is_open else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	for line: ChatLine in lines.get_children():
		line.is_kept = is_open
	_scroll_down()

func _scroll_down() -> void:
	scroll.set_deferred("scroll_vertical", ceili(scroll.get_v_scroll_bar().max_value))

func _add_line() -> ChatLine:
	var line := line_scene.instantiate() as ChatLine
	line.is_kept = _is_open
	lines.add_child(line)
	if lines.get_child_count() > max_lines:
		lines.get_child(0).queue_free()
	return line

func _on_local_player_ready(player: Player) -> void:
	_player = player
	if _chat:
		return
	_chat = ChatSystem.find_for(self)
	if _chat:
		_chat.message_received.connect(_on_message_received)
		_chat.notice_received.connect(_on_notice_received)

func _on_message_received(sender: PlayerInfo, text: String) -> void:
	_add_line().set_message(sender, text)

func _on_notice_received(text: String) -> void:
	_add_line().set_notice(text)

func _on_text_submitted(text: String) -> void:
	_close()
	if _chat:
		_chat.send(text)

# A click somewhere else would leave the chat open with nothing to type in.
func _on_focus_exited() -> void:
	if _is_open:
		line_edit.edit.call_deferred()

func _on_pause_toggled(is_paused: bool) -> void:
	_is_paused = is_paused
	if is_paused:
		_close(false)
