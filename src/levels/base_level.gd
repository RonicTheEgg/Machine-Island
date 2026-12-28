@abstract
class_name BaseLevel extends Node3D

@abstract func get_default_player_spawn() -> Vector3

## Height of the ground under a global position. A level without terrain is flat.
func get_ground_height(at : Vector3) -> float:
	return at.y
