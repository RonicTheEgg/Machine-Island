extends Control


func _on_host_pressed() -> void:
	NetworkHandler.start_server()
