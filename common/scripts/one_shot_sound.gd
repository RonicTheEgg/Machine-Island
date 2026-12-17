class_name OneShotSound extends AudioStreamPlayer3D
## Plays one sound in the world and removes itself. Local to the peer that calls
## it: every peer that should hear it has to play it.

const SFX_BUS: StringName = &"SFX"

## The sound moves with new_parent. extra_db is added to the sound's own volume.
static func play_at(sound: SoundData, new_parent: Node, at: Vector3, extra_db: float = 0.0) -> void:
	if !sound or !sound.stream or !new_parent or !new_parent.is_inside_tree():
		return
	var player := OneShotSound.new()
	player.stream = sound.stream
	player.volume_db = sound.volume_db + extra_db
	player.pitch_scale = sound.pitch_scale
	player.max_distance = sound.max_distance
	player.bus = SFX_BUS
	new_parent.add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()
