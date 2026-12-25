@tool
class_name BonusDrop extends Resource
## Something that can come on top of the normal loot of a container or an enemy,
## with its own chance. Data only, rolled by the server.

@export var item: ItemData
## How often there is any of it. 1 is always.
@export_range(0.0, 1.0, 0.01) var chance: float = 1.0
@export_range(1, 64, 1) var min_amount: int = 1
@export_range(1, 64, 1) var max_amount: int = 1

## Server and singleplayer. How many come out this time, 0 for none. luck (0 is
## none) raises the chance.
func roll(luck: float = 0.0) -> int:
	if !item or randf() >= chance * (1.0 + luck):
		return 0
	return randi_range(min_amount, max_amount)
