extends Control

const VERSION_SETTING : String = "application/config/version"
const GAME_NAME : String = "application/config/name"

@onready var fps: Label = %FPS
@onready var version: Label = %Version
@onready var name_label: Label = %Name

func _ready() -> void:
	version.text = "v" + ProjectSettings.get_setting(VERSION_SETTING)
	name_label.text = ProjectSettings.get_setting(GAME_NAME)

func _process(_delta: float) -> void:
	fps.text = "FPS: " + str(Engine.get_frames_per_second())
