class_name Reticle extends Control
## Crosshair of the local player, with a prompt under it that shows which input
## does what. Hidden on players this peer does not control.

@export var default : Texture2D
## Looking at an item that can be picked up.
@export var grab : Texture2D
## Looking at something the tool in hand is made for.
@export var chop : Texture2D
## Looking at something that can be hit, without the right tool.
@export var punch : Texture2D
@export var parent : Node3D

@export_group("Prompt icons")
@export var interact_icon : Texture2D
@export var attack_icon : Texture2D

@onready var texture_rect : TextureRect = %TextureRect
@onready var prompt : Control = %Prompt
@onready var prompt_icon : TextureRect = %PromptIcon
@onready var prompt_label : Label = %PromptLabel

func _ready() -> void:
	if !parent.is_local:
		visible = false
		return
	change_reticle("default")

## prompt_text is shown next to the input icon. Empty hides the prompt. "blocked"
## shows only the text, for something the input does nothing to.
func change_reticle(texture : String, prompt_text : String = "") -> void:
	match texture:
		"default" : _show(default, null, prompt_text)
		"grab" : _show(grab, interact_icon, prompt_text)
		"chop" : _show(chop, attack_icon, prompt_text)
		"punch" : _show(punch, attack_icon, prompt_text)
		"blocked" : _show(default, null, prompt_text)
		var unknown_texture: push_error("unknown texture in reticle: ", unknown_texture)

func _show(texture : Texture2D, icon : Texture2D, prompt_text : String) -> void:
	texture_rect.texture = texture
	prompt_icon.texture = icon
	prompt_label.text = prompt_text
	prompt_icon.visible = icon != null
	prompt.visible = !prompt_text.is_empty()
