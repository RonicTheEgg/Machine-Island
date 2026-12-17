class_name ImpactSoundComponent extends Node
## Plays a sound when its body hits something. The peer that simulates the body
## (server or singleplayer) notices the hit and tells the others, one small
## unreliable packet per hit.

@export var parent: RigidBody3D
@export var sound: SoundData
## Slower hits are silent, in m/s.
@export var min_speed: float = 1.5
## Shortest time between two sounds, in seconds.
@export var min_interval: float = 0.25

var _last_velocity: Vector3 = Vector3.ZERO
var _time_left: float = 0.0

func _ready() -> void:
	if !parent or !sound:
		push_error("impact sound component is missing a reference")
		set_physics_process(false)
		return
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		set_physics_process(false)
		return
	parent.contact_monitor = true
	parent.max_contacts_reported = maxi(parent.max_contacts_reported, 1)
	parent.body_entered.connect(_on_body_entered)

# The velocity is already changed when body_entered arrives, so remember it.
func _physics_process(delta: float) -> void:
	_time_left = maxf(_time_left - delta, 0.0)
	_last_velocity = parent.linear_velocity

static func find_in(node: Node) -> ImpactSoundComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ImpactSoundComponent:
			return child as ImpactSoundComponent
	return null

# Server and singleplayer.
func _on_body_entered(_body: Node) -> void:
	if _time_left > 0.0 or _last_velocity.length() < min_speed:
		return
	_time_left = min_interval
	_play()
	if NetworkHandler.using_multiplayer:
		_show_impact.rpc()

func _play() -> void:
	OneShotSound.play_at(sound, parent, parent.global_position)

# Clients. A lost packet only skips a sound.
@rpc("authority", "call_remote", "unreliable")
func _show_impact() -> void:
	_play()
