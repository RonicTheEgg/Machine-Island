@tool
class_name LootEntry extends Resource
## One thing a container can hold, and how likely it is.

@export var item: ItemData
## Chance compared to the other entries of the same container.
@export_range(0.0, 100.0, 0.5) var weight: float = 1.0
