class_name LoopSound extends Node
## Plays one looping sound and fades it towards a level, 0 (silent) to 1 (full).
## Stops playing, and costs nothing, while silent. Local to the peer that uses it. The stream has
## to be imported with loop on.

const SFX_BUS: StringName = &"SFX"

## Level per second.
var fade_speed: float = 3.0
## Added to the sound's own volume.
var extra_db: float = 0.0

var _sound: SoundData = null
var _player_2d: AudioStreamPlayer = null
var _player_3d: AudioStreamPlayer3D = null
var _level: float = 0.0
var _target: float = 0.0

func _process(delta: float) -> void:
	if _player_3d and !_player_3d.is_inside_tree():
		return
	_level = move_toward(_level, _target, fade_speed * delta)
	var is_playing := _player_2d.playing if _player_2d else _player_3d.playing
	if _level <= 0.0:
		if is_playing:
			_set_playing(false)
		# Silent and staying so: nothing to do until set_level().
		if _target <= 0.0:
			set_process(false)
		return
	var volume := _sound.volume_db + extra_db + linear_to_db(_level)
	if _player_2d:
		_player_2d.volume_db = volume
	else:
		_player_3d.volume_db = volume
	if !is_playing:
		_set_playing(true)

func _exit_tree() -> void:
	# The 3D player hangs on the holder, which needs a Node3D parent.
	if _player_3d and is_instance_valid(_player_3d):
		_player_3d.queue_free()

## Not positional, for the local player's own sounds.
static func create_2d(sound: SoundData, holder: Node) -> LoopSound:
	var loop := LoopSound.new()
	loop._sound = sound
	loop._player_2d = AudioStreamPlayer.new()
	loop._player_2d.stream = sound.stream
	loop._player_2d.pitch_scale = sound.pitch_scale
	loop._player_2d.bus = SFX_BUS
	loop.add_child(loop._player_2d)
	holder.add_child(loop)
	return loop

## Positional, at offset from holder, and moves with it. Added on the next idle
## frame.
static func create_3d(sound: SoundData, holder: Node3D, offset: Vector3) -> LoopSound:
	var loop := LoopSound.new()
	loop._sound = sound
	loop._player_3d = AudioStreamPlayer3D.new()
	loop._player_3d.stream = sound.stream
	loop._player_3d.pitch_scale = sound.pitch_scale
	loop._player_3d.max_distance = sound.max_distance
	loop._player_3d.bus = SFX_BUS
	loop._player_3d.position = offset
	# Deferred, because the holder may still be setting up its children.
	holder.add_child.call_deferred(loop._player_3d)
	holder.add_child.call_deferred(loop)
	return loop

## 0 is silent, 1 is full. It fades there at fade_speed.
func set_level(level: float) -> void:
	_target = clampf(level, 0.0, 1.0)
	if _target > 0.0 or _level > 0.0:
		set_process(true)

func set_pitch(pitch: float) -> void:
	if _player_2d:
		_player_2d.pitch_scale = _sound.pitch_scale * pitch
	else:
		_player_3d.pitch_scale = _sound.pitch_scale * pitch

func _set_playing(on: bool) -> void:
	if _player_2d:
		if on:
			_player_2d.play()
		else:
			_player_2d.stop()
	elif on:
		_player_3d.play()
	else:
		_player_3d.stop()
