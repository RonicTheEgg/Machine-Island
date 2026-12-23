class_name UiSoundPlayer extends Node
## Plays the sounds of the menus, the inventory, the local player's items and its
## respawn.
## Each peer, for itself only. Finds buttons and slots by itself, so new UI gets
## sounds without extra work.

const MAX_SOUNDS: int = 16

@export_group("Menus")
@export var click: SoundData
@export var hover: SoundData
@export var open: SoundData
@export var close: SoundData
@export var confirm: SoundData
@export var error: SoundData

@export_group("Items")
@export var slot_click: SoundData
@export var hotbar_select: SoundData
@export var pickup: SoundData
@export var drop: SoundData
@export var tool_break: SoundData

@export_group("Player")
@export var respawn: SoundData

var _playback: AudioStreamPlaybackPolyphonic = null
var _hotbar_index: int = 0

@onready var player: AudioStreamPlayer = %AudioStreamPlayer

func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)

func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)

func _ready() -> void:
	var stream := AudioStreamPolyphonic.new()
	stream.polyphony = MAX_SOUNDS
	player.stream = stream
	player.play()
	_playback = player.get_stream_playback() as AudioStreamPlaybackPolyphonic

	Events.inventory_toggled.connect(_on_toggled)
	Events.pause_toggled.connect(_on_toggled)
	Events.room_hosted.connect(_on_room_opened)
	Events.room_joined.connect(_on_room_opened)
	Events.network_error.connect(_on_network_error)
	Events.local_player_ready.connect(_on_local_player_ready)
	Events.local_player_respawned.connect(_play.bind(respawn))

func _play(sound: SoundData) -> void:
	if _playback and sound and sound.stream:
		_playback.play_stream(sound.stream, 0.0, sound.volume_db, sound.pitch_scale)

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(_play_click)
		node.mouse_entered.connect(_on_button_hovered.bind(node))
	elif node is InventorySlotUI:
		node.slot_clicked.connect(_on_slot_clicked)
		node.slot_double_clicked.connect(_play.bind(slot_click).unbind(1))
	elif node is InventoryUI:
		node.item_spread.connect(_play.bind(slot_click))

func _play_click() -> void:
	_play(click)

func _on_button_hovered(button: BaseButton) -> void:
	if !button.disabled:
		_play(hover)

func _on_slot_clicked(_index: int, _button: MouseButton) -> void:
	_play(slot_click)

func _on_toggled(is_open: bool) -> void:
	_play(open if is_open else close)

func _on_room_opened(_room_id: String) -> void:
	_play(confirm)

func _on_network_error(_message: String) -> void:
	_play(error)

func _on_local_player_ready(local_player: Player) -> void:
	var inventory := InventoryComponent.find_in(local_player)
	if inventory:
		_hotbar_index = inventory.selected_hotbar_index
		inventory.hotbar_selection_changed.connect(_on_hotbar_selection_changed)
		inventory.item_broke.connect(_on_item_broke)
	var actions := InventoryActionsComponent.find_in(local_player)
	if actions:
		actions.item_dropped.connect(_on_item_dropped)
	var interaction := InteractionController.find_in(local_player)
	if interaction:
		interaction.item_picked_up.connect(_on_item_picked_up)

func _on_hotbar_selection_changed(index: int) -> void:
	if index != _hotbar_index:
		_play(hotbar_select)
	_hotbar_index = index

func _on_item_broke(_item: ItemData) -> void:
	_play(tool_break)

func _on_item_picked_up(_item: ItemData) -> void:
	_play(pickup)

func _on_item_dropped(_item: ItemData) -> void:
	_play(drop)
