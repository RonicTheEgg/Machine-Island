class_name BuildData extends Resource
## Something players can build: what it costs, where it fits and which scene it
## is. An addition to something that stands already has no scene.

const _HULL_POINTS: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0), Vector2(1.0, 0.0), Vector2(-1.0, 0.0),
	Vector2(0.8, 0.75), Vector2(-0.8, 0.75), Vector2(0.8, -0.75), Vector2(-0.8, -0.75),
]

@export var build_name: String = ""
@export var costs: Array[ItemCost] = []
## Part of every cost that drops when it is broken, rounded down.
@export_range(0.0, 1.0, 0.05) var refund_share: float = 0.5
## A path, because the scene refers back to this resource. Its root is a Structure.
@export_file("*.tscn") var scene_path: String = ""
## Played with the usual building sound when it is placed. Optional.
@export var place_sound: SoundData

@export_group("Placing")
## Shown where it would go. Visual only: no physics or scripts.
@export var preview: PackedScene
@export var preview_scale: float = 1.0
## Nothing else may stand this close to its middle.
@export_range(0.1, 20.0, 0.05, "suffix:m") var radius: float = 1.0
## Steepest ground it can stand on.
@export_range(0.0, 90.0, 1.0, "suffix:°") var max_slope: float = 20.0

@export_group("On the water")
## Goes on the water instead of the ground.
@export var floats: bool = false
## Half the width and half the length.
@export var hull: Vector2 = Vector2.ZERO
## Height of its origin above the surface.
@export var float_height: float = 0.0
## Shallowest water it can be placed in.
@export_range(0.0, 10.0, 0.05, "suffix:m") var min_depth: float = 0.6
## Nearest and furthest its middle can be placed from the player.
@export var water_reach: Vector2 = Vector2(4.0, 8.0)

## For prompts, like "4 Stone, 2 Log".
func get_cost_text() -> String:
	var parts: PackedStringArray = []
	for cost: ItemCost in costs:
		parts.append("%d %s" % [cost.amount, cost.item.item_name])
	return ", ".join(parts)

func get_refund(cost: ItemCost) -> int:
	return floori(cost.amount * refund_share)

## Points around the edge of the hull and its middle, for checking what is under it.
func get_hull_points(at: Vector3, yaw: float) -> PackedVector3Array:
	var points: PackedVector3Array = []
	for corner: Vector2 in _HULL_POINTS:
		points.append(at + Vector3(corner.x * hull.x, 0.0, corner.y * hull.y).rotated(Vector3.UP, yaw))
	return points
