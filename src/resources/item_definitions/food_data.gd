class_name FoodData extends Resource
## What eating an item does, and what it turns into over a campfire. Put it in
## ItemData.food_data.

## Hunger it fills.
@export_range(0, 100) var hunger: int = 10
## Health it gives. Negative for raw food, which hurts but never kills.
@export_range(-100, 100) var health: int = 0
## How long the key has to be held.
@export_range(0.1, 10.0, 0.1, "suffix:s") var eat_time: float = 1.5

@export_group("Cooking")
## What it becomes on the stand over a campfire. Empty if it can't hang there.
@export var cooked_item: ItemData
## Time over a burning fire until it is cooked.
@export_range(1.0, 600.0, 1.0, "suffix:s") var cook_time: float = 30.0
