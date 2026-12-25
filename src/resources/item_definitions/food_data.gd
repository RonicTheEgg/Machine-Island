class_name FoodData extends Resource
## What eating or drinking an item does, and what it turns into over a campfire.
## Put it in ItemData.food_data.

## Hunger it fills.
@export_range(0, 100) var hunger: int = 10
## Health it gives. Negative for raw food, which hurts but never kills.
@export_range(-100, 100) var health: int = 0
## How long that health takes to arrive. 0 is all at once.
@export_range(0.0, 60.0, 0.5, "suffix:s") var heal_time: float = 0.0
## How long the key has to be held.
@export_range(0.1, 10.0, 0.1, "suffix:s") var eat_time: float = 1.5
## On for bottles: tipped up and gulped instead of bitten.
@export var is_drink: bool = false
## One of these starts when it is eaten, picked at random by the server. So nobody
## can know which one it will be.
@export var random_effects: Array[StatusEffectData] = []

@export_group("Cooking")
## What it becomes on the stand over a campfire. Empty if it can't hang there.
@export var cooked_item: ItemData
## Time over a burning fire until it is cooked.
@export_range(1.0, 600.0, 1.0, "suffix:s") var cook_time: float = 30.0
