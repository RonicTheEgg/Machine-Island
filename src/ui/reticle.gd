class_name Reticle extends Control

@export var default : Texture2D
@export var grab : Texture2D
@export var parent : Node3D

@onready var texture_rect: TextureRect = %TextureRect

func _ready() -> void:
	if !parent.is_local:
		visible = false
		return
	change_reticle("default")

func change_reticle(texture : String) -> void:
	match texture:
		"default" : texture_rect.texture = default
		"grab" : texture_rect.texture = grab
		var unknown_texture: push_error("unknown texture in reticle: ", unknown_texture)
