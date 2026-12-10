extends Control

func _ready() -> void:
	if !NetworkHandler.using_multiplayer:
		visible = false

func _on_host_pressed() -> void:
	NetworkHandler.start_server()

func _on_join_pressed() -> void:
	NetworkHandler.start_client()
	visible = false
