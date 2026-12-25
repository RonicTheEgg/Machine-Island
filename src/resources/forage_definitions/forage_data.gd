@tool
class_name ForageData extends Resource
## A kind of wild plant: where it grows, what picking it gives and when it is ripe
## again. Data only.

enum Habitat {
	## Anywhere above the beach that is flat enough for a tree.
	ANYWHERE,
	FOREST,
	MEADOW,
	BEACH,
}

@export var plant_name: String = "Berries"
## One is picked at random for every plant.
@export var scenes: Array[PackedScene] = []

@export_group("Growing")
## Plants of this kind on the whole island.
@export_range(0, 900, 1) var count: int = 50
@export var habitat: Habitat = Habitat.ANYWHERE
## Smallest and largest number of plants that stand together.
@export var patch_size: Vector2i = Vector2i.ONE
## This many patches grow on every isolated island. They are part of the count.
@export_range(0, 20) var patches_per_island: int = 0
@export_range(0.0, 20.0, 0.5, "suffix:m") var patch_radius: float = 3.0
## Least distance between two patches.
@export_range(0.0, 200.0, 1.0, "suffix:m") var patch_spacing: float = 10.0
@export var scale_range: Vector2 = Vector2(0.9, 1.1)
## Free space a plant needs around its middle, before its scale.
@export_range(0.1, 5.0, 0.05, "suffix:m") var radius: float = 0.5
## No grass this close to the middle, so it doesn't hide the plant. Before its scale.
@export_range(0.0, 5.0, 0.05, "suffix:m") var grass_gap: float = 0.0

@export_group("Walking through")
## Whoever is this close to the middle is slowed down. Before its scale, 0 for never.
@export_range(0.0, 5.0, 0.05, "suffix:m") var slow_radius: float = 0.0
## Part of the normal speed that is left there.
@export_range(0.1, 1.0, 0.05) var slow_factor: float = 0.6

@export_group("Picking")
@export var item: ItemData
@export_range(1, 64, 1) var min_amount: int = 1
@export_range(1, 64, 1) var max_amount: int = 1
## Comes on top of the item, with its own chance.
@export var seed_item: ItemData
@export_range(0.0, 1.0, 0.01) var seed_chance: float = 0.3
## Days and nights until it can be picked again. 0 is never.
@export_range(0.0, 30.0, 0.5, "suffix:d") var regrow_days: float = 0.0
## Played at the plant on every peer.
@export var pick_sound: SoundData

## Server and singleplayer. How many items come off this time.
func roll_amount() -> int:
	return randi_range(min_amount, max_amount)

## Server and singleplayer. True if a seed comes with it this time. luck is the
## picker's, 0 is none.
func roll_seed(luck: float = 0.0) -> bool:
	return seed_item != null and randf() < seed_chance * (1.0 + luck)
