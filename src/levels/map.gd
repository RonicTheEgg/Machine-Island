class_name Map extends BaseLevel

@export var player_spawn_marker : Marker3D
@export var terrain : Terrain

func get_default_player_spawn() -> Vector3:
	return player_spawn_marker.global_position

func get_ground_height(at : Vector3) -> float:
	return terrain.get_ground_height(at) if terrain else at.y
