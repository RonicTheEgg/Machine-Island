class_name PauseMenu extends Control

@export var menu_on : bool = false
@export var main_game : MainGame

func _ready() -> void:
	visible = menu_on

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		set_pause(!menu_on)


func set_pause(pause : bool) -> void:
	menu_on = pause
	visible = menu_on
	if menu_on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if !NetworkHandler.using_multiplayer:
		get_tree().paused = menu_on
	Events.pause_toggled.emit(menu_on)

func _on_resume_pressed() -> void:
	set_pause(false)

func _on_quit_pressed() -> void:
	main_game.quit_game()
