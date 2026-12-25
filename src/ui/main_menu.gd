extends Control
## Host and join screen. Runs on each peer for itself only (pure UI, nothing is
## synced). Host and Join stay disabled until the relay has authenticated. After
## hosting it shows the room id, the rules and Play, which starts the world; after
## joining it waits for the host. It hides once the own player is in the world.
## After a session ends (host left, connection lost) it shows the reason.

## The host sets these before pressing Play.
@export var rules : GameRules

@onready var host_button : Button = %Host
@onready var join_button : Button = %Join
@onready var line_edit : LineEdit = %LineEdit
@onready var status : Label = %Status
@onready var warning : Label = %Warning
@onready var profile_picker : ProfilePicker = %ProfilePicker
@onready var room_info : VBoxContainer = %RoomInfo
@onready var room_id_field : LineEdit = %RoomId
@onready var world_seed : LineEdit = %WorldSeed
@onready var friendly_fire : CheckButton = %FriendlyFire
@onready var keep_inventory : CheckButton = %KeepInventory

func _ready() -> void:
	if !NetworkHandler.using_multiplayer:
		visible = false
		return
	if rules:
		world_seed.text = rules.world_seed
		friendly_fire.set_pressed_no_signal(rules.friendly_fire)
		keep_inventory.set_pressed_no_signal(rules.keep_inventory)
	Events.relay_authenticated.connect(_on_relay_authenticated)
	Events.room_hosted.connect(_on_room_hosted)
	Events.room_joined.connect(_on_room_joined)
	Events.world_started.connect(_on_world_started)
	Events.local_player_ready.connect(_on_local_player_ready)
	Events.network_error.connect(_on_network_error)
	if NetworkHandler.can_start_room():
		_set_busy(false, "")
	else:
		_set_busy(true, "Connecting to relay...")
	var reason : String = NetworkHandler.take_disconnect_reason()
	if !reason.is_empty():
		_show_warning(reason)

func _on_host_pressed() -> void:
	profile_picker.save()
	warning.visible = false
	_set_busy(true, "Hosting...")
	NetworkHandler.start_server()

func _on_join_pressed() -> void:
	if line_edit.text.strip_edges().is_empty():
		_show_warning("please enter a room id")
		return
	warning.visible = false
	profile_picker.save()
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

# Host only. The room is already open; this starts the world for everyone in it.
func _on_play_pressed() -> void:
	if rules:
		rules.world_seed = world_seed.text
	Events.host_play_requested.emit()

func _on_relay_authenticated() -> void:
	_set_busy(false, "")

func _on_room_hosted(room_id : String) -> void:
	_show_status_only("")
	warning.visible = false
	room_id_field.text = room_id
	room_info.visible = true

# Client. The host may not have pressed Play yet.
func _on_room_joined(_room_id : String) -> void:
	warning.visible = false
	_show_status_only("Waiting for the host to start...")

func _on_world_started() -> void:
	_show_status_only("Building the island...")

func _on_local_player_ready(_player : Player) -> void:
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

func _show_status_only(text : String) -> void:
	host_button.visible = false
	join_button.visible = false
	line_edit.visible = false
	profile_picker.visible = false
	room_info.visible = false
	status.text = text
	status.visible = !text.is_empty()

func _show_warning(text : String) -> void:
	warning.text = text
	warning.visible = true
