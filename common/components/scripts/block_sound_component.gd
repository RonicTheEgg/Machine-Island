class_name BlockSoundComponent extends Node
## Plays the sounds of raising the guard, blocking, parrying and a broken guard.
## Every peer follows BlockComponent, so nothing extra is sent.

@export var parent: Player
@export var block: BlockComponent
@export var tool_component: ToolComponent
@export var raise_sound: SoundData
@export var parry_sound: SoundData
@export var break_sound: SoundData
## Where the sounds play, above the player's feet, in metres.
@export var height: float = 1.8

func _ready() -> void:
	if !parent or !block or !tool_component:
		push_error("block sound component is missing a reference")
		return
	block.state_changed.connect(_on_state_changed)
	block.hit_blocked.connect(_on_hit_blocked)
	block.hit_parried.connect(_on_hit_parried)

static func find_in(node: Node) -> BlockSoundComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is BlockSoundComponent:
			return child as BlockSoundComponent
	return null

func _play(sound: SoundData) -> void:
	OneShotSound.play_at(sound, parent, parent.global_position + Vector3.UP * height)

func _on_state_changed(state: BlockComponent.State) -> void:
	if state == BlockComponent.State.RAISED:
		_play(raise_sound)
	elif state == BlockComponent.State.STAGGERED:
		_play(break_sound)

func _on_hit_blocked() -> void:
	_play(tool_component.get_tool().block_sound)

func _on_hit_parried() -> void:
	_play(parry_sound)
