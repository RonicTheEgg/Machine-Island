class_name MainGame extends Node

#func _process(_delta: float) -> void:
	#if Input.is_action_just_pressed("debug_quit"):
		#quit_game()

func quit_game() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()
