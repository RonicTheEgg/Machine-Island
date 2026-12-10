extends Control

@onready var line_edit: LineEdit = %LineEdit
@onready var warning: Label = %Warning

func _ready() -> void:
	if !NetworkHandler.using_multiplayer:
		visible = false

func _on_host_pressed() -> void:
	NetworkHandler.start_server()

func _on_join_pressed() -> void:
	if line_edit.text.is_empty():
		warning.visible = true
		return
	NetworkHandler.start_client(line_edit.text)
	visible = false
