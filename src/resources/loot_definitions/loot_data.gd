@tool
class_name LootData extends Resource
## A kind of container: what it looks like, how long it takes to open and what
## can be in it.

@export var container_name: String = "Box"
## Seconds the interact key has to be held.
@export_range(0.0, 10.0, 0.1, "suffix:s") var open_time: float = 1.0
## One is picked at random for every container.
@export var scenes: Array[PackedScene] = []
## Containers of this kind on the whole island.
@export_range(0, 500, 1) var count: int = 10
## Free space needed around the middle of the container.
@export_range(0.1, 5.0, 0.05, "suffix:m") var radius: float = 0.6

@export_group("Loot")
@export var min_items: int = 1
@export var max_items: int = 2
@export var entries: Array[LootEntry] = []
## Comes on top of the items above, each with its own chance.
@export var bonus_drops: Array[BonusDrop] = []

## Server and singleplayer. Picks what is in one container, one entry per item,
## then the bonus drops.
func roll_items() -> Array[ItemData]:
	var items: Array[ItemData] = []
	for i: int in randi_range(min_items, max_items):
		var item := _pick_item()
		if item:
			items.append(item)
	for bonus: BonusDrop in bonus_drops:
		for i: int in bonus.roll():
			items.append(bonus.item)
	return items

func _pick_item() -> ItemData:
	var total := 0.0
	for entry: LootEntry in entries:
		total += entry.weight
	var roll := randf() * total
	for entry: LootEntry in entries:
		roll -= entry.weight
		if roll < 0.0:
			return entry.item
	return null
