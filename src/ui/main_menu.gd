extends Control
## Host and join screen. Runs on each peer for itself only (pure UI, nothing is
## synced). After hosting, it shows the room id so the host can share it.

@onready var host_button : Button = %Host
@onready var join_button : Button = %Join
@onready var line_edit : LineEdit = %LineEdit
@onready var warning : Label = %Warning
@onready var room_info : VBoxContainer = %RoomInfo
@onready var room_id_field : LineEdit = %RoomId

func _ready() -> void:
	if !NetworkHandler.using_multiplayer:
		visible = false
		return
	Events.room_hosted.connect(_on_room_hosted)

func _on_host_pressed() -> void:
	# Stops a second Host or a Join while the room is being opened.
	host_button.disabled = true
	join_button.disabled = true
	warning.visible = false
	NetworkHandler.start_server()

func _on_join_pressed() -> void:
	if line_edit.text.is_empty():
		warning.visible = true
		return
	NetworkHandler.start_client(line_edit.text)
	visible = false

func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(room_id_field.text)

func _on_continue_pressed() -> void:
	visible = false

func _on_room_hosted(room_id : String) -> void:
	host_button.visible = false
	join_button.visible = false
	line_edit.visible = false
	warning.visible = false
	room_id_field.text = room_id
	room_info.visible = true
