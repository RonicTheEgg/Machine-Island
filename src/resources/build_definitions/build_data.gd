class_name BuildData extends Resource
## Something players can build: what it costs, where it fits and which scene it
## is. An addition to something that stands already has no scene.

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

## For prompts, like "4 Stone, 2 Log".
func get_cost_text() -> String:
	var parts: PackedStringArray = []
	for cost: ItemCost in costs:
		parts.append("%d %s" % [cost.amount, cost.item.item_name])
	return ", ".join(parts)

func get_refund(cost: ItemCost) -> int:
	return floori(cost.amount * refund_share)
