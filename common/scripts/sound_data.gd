class_name SoundData extends Resource
## A sound and how to play it. The stream is usually an AudioStreamRandomizer
## with a few variants, so repeated sounds don't get tiring.

@export var stream: AudioStream
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = 0.0
@export_range(0.1, 2.0, 0.05) var pitch_scale: float = 1.0
## How far away it can be heard, in metres. Only used in the world, not in the UI.
@export var max_distance: float = 40.0
