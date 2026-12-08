class_name TestLevel01 extends BaseLevel

@export var player_spawn_marker : Marker3D

func get_default_player_spawn() -> Vector3:
	return player_spawn_marker.global_position
