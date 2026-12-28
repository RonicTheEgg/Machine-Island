class_name HarvestData extends Resource
## How an object is harvested with tools: which tool works best, how many hits
## it takes and what it drops. Hits and drops grow with the object's size.

## What an object is hit with, for the effects.
enum HitKind {
	## Bare hands, or an item that is no tool.
	PUNCH,
	WRONG_TOOL,
	BEST_TOOL,
}

@export var best_tool: ToolData.ToolType = ToolData.ToolType.AXE
## Shown next to the reticle when the best tool is in hand.
@export var verb: String = "Chop"
## Hits with the best tool, for the smallest and the largest object.
@export var min_hits: int = 4
@export var max_hits: int = 7
## How many times more hits it takes with bare hands or any other tool.
@export_range(1, 10, 1) var wrong_tool_factor: int = 3
## Only the best tool does damage. wrong_tool_factor is ignored.
@export var needs_best_tool: bool = false
## Shown next to the reticle without the best tool, if it is needed.
@export var needs_tool_text: String = ""

@export_group("Drops")
@export var drop_item: ItemData
@export var min_drops: int = 2
@export var max_drops: int = 4

## Damage the object takes before it breaks. size is 0 (smallest) to 1 (largest).
func get_health(size: float) -> int:
	return roundi(lerpf(min_hits, max_hits, clampf(size, 0.0, 1.0))) * wrong_tool_factor

func get_damage(tool: ToolData) -> int:
	if is_best_tool(tool):
		return wrong_tool_factor
	return 0 if needs_best_tool else 1

func get_drop_count(size: float) -> int:
	return roundi(lerpf(min_drops, max_drops, clampf(size, 0.0, 1.0)))

func is_best_tool(tool: ToolData) -> bool:
	return tool != null and tool.tool_type == best_tool

func get_hit_kind(tool: ToolData) -> HitKind:
	if is_best_tool(tool):
		return HitKind.BEST_TOOL
	return HitKind.PUNCH if tool == null or tool.tool_type == ToolData.ToolType.HAND else HitKind.WRONG_TOOL
