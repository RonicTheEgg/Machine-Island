class_name MainGame extends Node
## Root of the game scene. Quits the game, and reloads itself back to the main
## menu when a multiplayer session ends. Runs on every peer for itself.

func _ready() -> void:
	Events.session_ended.connect(_on_session_ended)

# Not polled, so typing the key in a text field doesn't quit.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_quit"):
		quit_game()

#func _process(_delta: float) -> void:
	#if Input.is_action_just_pressed("debug_quit"):
		#quit_game()

func quit_game() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()

## Reloads the game scene, which frees the world and shows the main menu again.
func return_to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene()

func _on_session_ended(_reason : String) -> void:
	return_to_menu()
