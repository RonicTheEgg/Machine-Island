extends Control
## Host and join screen. Runs on each peer for itself only (pure UI, nothing is
## synced). Host and Join stay disabled until the relay has authenticated. After
## hosting it shows the room id and Play, which puts the host in its own game;
## after joining it hides once the room connects.
## After a session ends (host left, connection lost) it shows the reason.

## The host sets these before pressing Play.
@export var rules : GameRules

@onready var host_button : Button = %Host
@onready var join_button : Button = %Join
@onready var line_edit : LineEdit = %LineEdit
@onready var status : Label = %Status
@onready var warning : Label = %Warning
@onready var room_info : VBoxContainer = %RoomInfo
@onready var room_id_field : LineEdit = %RoomId
@onready var friendly_fire : CheckButton = %FriendlyFire
@onready var keep_inventory : CheckButton = %KeepInventory

func _ready() -> void:
	if !NetworkHandler.using_multiplayer:
		visible = false
		return
	if rules:
		friendly_fire.set_pressed_no_signal(rules.friendly_fire)
		keep_inventory.set_pressed_no_signal(rules.keep_inventory)
	Events.relay_authenticated.connect(_on_relay_authenticated)
	Events.room_hosted.connect(_on_room_hosted)
	Events.room_joined.connect(_on_room_joined)
	Events.network_error.connect(_on_network_error)
	if NetworkHandler.can_start_room():
		_set_busy(false, "")
	else:
		_set_busy(true, "Connecting to relay...")
	var reason : String = NetworkHandler.take_disconnect_reason()
	if !reason.is_empty():
		_show_warning(reason)

func _on_host_pressed() -> void:
	warning.visible = false
	_set_busy(true, "Hosting...")
	NetworkHandler.start_server()

func _on_join_pressed() -> void:
	if line_edit.text.strip_edges().is_empty():
		_show_warning("please enter a room id")
		return
	warning.visible = false
	_set_busy(true, "Joining...")
	NetworkHandler.start_client(line_edit.text.strip_edges())

func _on_copy_pressed() -> void:
	DisplayServer.clipboard_set(room_id_field.text)

# Host only.
func _on_friendly_fire_toggled(is_on : bool) -> void:
	if rules:
		rules.friendly_fire = is_on

# Host only.
func _on_keep_inventory_toggled(is_on : bool) -> void:
	if rules:
		rules.keep_inventory = is_on

# Host only. The room is already open; this asks for the host's own player.
func _on_play_pressed() -> void:
	visible = false
	Events.host_play_requested.emit()

func _on_relay_authenticated() -> void:
	_set_busy(false, "")

func _on_room_hosted(room_id : String) -> void:
	host_button.visible = false
	join_button.visible = false
	line_edit.visible = false
	status.visible = false
	warning.visible = false
	room_id_field.text = room_id
	room_info.visible = true

func _on_room_joined(_room_id : String) -> void:
	visible = false

func _on_network_error(message : String) -> void:
	if !visible:
		return
	if NetworkHandler.can_start_room():
		# A host or join failed; let the player try again.
		_set_busy(false, "")
		_show_warning(message)
	else:
		# Authentication failed; nothing can be hosted or joined.
		_set_busy(true, "")
		_show_warning("Could not connect to the relay: " + message)

func _set_busy(busy : bool, status_text : String) -> void:
	host_button.disabled = busy
	join_button.disabled = busy
	status.text = status_text
	status.visible = !status_text.is_empty()

func _show_warning(text : String) -> void:
	warning.text = text
	warning.visible = true
