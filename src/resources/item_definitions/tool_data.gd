class_name ToolData extends Resource
## What an item can do when it is used as a tool. Put it in ItemData.tool_data.
## Read-only at runtime: the remaining durability lives in the InventorySlot.

enum ToolType {
	HAND,
	AXE,
	PICKAXE,
	HAMMER,
}

@export var tool_type: ToolType = ToolType.AXE
## Higher tiers are better tools (1 = starter).
@export var tier: int = 1
## Seconds from one swing to the next.
@export_range(0.1, 5.0, 0.05, "suffix:s") var use_cooldown: float = 0.6
## Health a hit takes from a player or an enemy.
@export_range(0, 200) var damage: int = 5
## Hits before the tool breaks. 0 means it never breaks.
@export var max_durability: int = 0

@export_group("Sounds")
## Every swing, hit or miss.
@export var swing_sound: SoundData
## A hit on a player or an enemy.
@export var hit_sound: SoundData
## Another hit landing on this tool while it blocks.
@export var block_sound: SoundData
