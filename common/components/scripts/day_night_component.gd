class_name DayNightComponent extends Node
## The level's clock: which day it is, day or night, and where the sun stands.
## Place it in the level. Every peer counts by itself; the server's clock is the
## real one. It sends its time now and then, and clients ask for it when they join.

## Every peer. The sun rose or set. Also emitted once when the clock starts and
## when a client hears the time for the first time.
signal phase_changed(day: int, is_night: bool)

const GROUP: StringName = &"day_night"

# A client without the time asks for it this often, in seconds.
const _ASK_INTERVAL: float = 2.0
# Daylight fades between these heights of the sun (1 is straight up).
const _DARK_HEIGHT: float = -0.25
const _BRIGHT_HEIGHT: float = 0.12

## From sunrise to sunset.
@export_range(1.0, 7200.0, 1.0, "suffix:s") var day_length: float = 600.0
## From sunset to sunrise.
@export_range(1.0, 7200.0, 1.0, "suffix:s") var night_length: float = 300.0
## Time after the first sunrise when a game starts. To look at the night, set it
## to just under the day length.
@export_range(0.0, 7200.0, 1.0, "suffix:s") var start_time: float = 60.0
## How far the sun's path leans away from straight overhead.
@export_range(0.0, 80.0, 1.0, "suffix:°") var sun_tilt: float = 35.0
## How often the server sends its time. Only corrects clocks that drifted.
@export_range(1.0, 120.0, 1.0, "suffix:s") var sync_interval: float = 10.0

# Every peer. Seconds since the first sunrise.
var _time: float = 0.0
# Every peer. The last announced phase: two per day, the day and then its night.
var _phase: int = -1
# The host's clock waits for Play, a client's for the host's time.
var _is_running: bool = false
var _sync_left: float = 0.0
var _ask_left: float = 0.0

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	_time = start_time
	if NetworkHandler.using_multiplayer:
		Events.host_play_requested.connect(_on_host_play_requested)
	else:
		_is_running = true

func _process(delta: float) -> void:
	if !_is_running:
		_ask_for_time(delta)
		return
	_time += delta
	_announce_phase()
	if NetworkHandler.using_multiplayer and multiplayer.is_server():
		_sync_left -= delta
		if _sync_left <= 0.0:
			_sync_left = sync_interval
			_correct_time.rpc(_time)

static func find_in(node: Node) -> DayNightComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is DayNightComponent:
			return child as DayNightComponent
	return null

## The clock of the loaded level, or null in a level without one. For things that
## are not part of the level (players, enemies, the HUD).
static func find_for(node: Node) -> DayNightComponent:
	if node == null or !node.is_inside_tree():
		return null
	return node.get_tree().get_first_node_in_group(GROUP) as DayNightComponent

## Every peer. Seconds since the first sunrise.
func get_time() -> float:
	return _time

## Every peer. The current day. The first is 1, and a new one starts at sunrise.
func get_day() -> int:
	return floori(_time / _get_cycle_length()) + 1

## Every peer. True from sunset to sunrise.
func is_night() -> bool:
	return fmod(_time, _get_cycle_length()) >= day_length

## Every peer. Points at the sun. Below the horizon at night.
func get_sun_direction() -> Vector3:
	var since_sunrise := fmod(_time, _get_cycle_length())
	var angle := PI * since_sunrise / day_length
	if since_sunrise >= day_length:
		angle = PI + PI * (since_sunrise - day_length) / night_length
	var tilt := deg_to_rad(sun_tilt)
	return Vector3(cos(angle), sin(angle) * cos(tilt), sin(angle) * sin(tilt))

## Every peer. 1 by day, 0 at night, in between around sunrise and sunset.
func get_daylight() -> float:
	return smoothstep(_DARK_HEIGHT, _BRIGHT_HEIGHT, get_sun_direction().y)

## Server and singleplayer. Moves the clock, in seconds since the first sunrise.
func set_time(time: float) -> void:
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return
	_start(time)
	if NetworkHandler.using_multiplayer:
		_receive_time.rpc(time)

func _get_cycle_length() -> float:
	return day_length + night_length

# Every peer. Also announces the current phase again.
func _start(time: float) -> void:
	_time = maxf(time, 0.0)
	_phase = -1
	_is_running = true
	_announce_phase()

# Every peer. Only goes forward, so a small correction around sunset can't
# announce the same night twice.
func _announce_phase() -> void:
	var phase := (get_day() - 1) * 2 + int(is_night())
	if phase <= _phase:
		return
	_phase = phase
	phase_changed.emit(get_day(), is_night())

# Client. Repeats until the host answers, because the relay can drop packets and
# the host may still be in its menu.
func _ask_for_time(delta: float) -> void:
	_ask_left -= delta
	if _ask_left > 0.0 or !NetworkHandler.using_multiplayer:
		return
	_ask_left = _ASK_INTERVAL
	if multiplayer.has_multiplayer_peer() and multiplayer.get_peers().has(1):
		_request_time.rpc_id(1)

# Host.
func _on_host_play_requested() -> void:
	if !_is_running:
		_start(start_time)

# Server.
@rpc("any_peer", "call_remote", "reliable")
func _request_time() -> void:
	if multiplayer.is_server() and _is_running:
		_receive_time.rpc_id(multiplayer.get_remote_sender_id(), _time)

# Clients. The time after joining, or after the server moved the clock.
@rpc("authority", "call_remote", "reliable")
func _receive_time(time: float) -> void:
	_start(time)

# Clients. A lost one doesn't matter, the next corrects the clock too.
@rpc("authority", "call_remote", "unreliable")
func _correct_time(time: float) -> void:
	if _is_running:
		_time = time
