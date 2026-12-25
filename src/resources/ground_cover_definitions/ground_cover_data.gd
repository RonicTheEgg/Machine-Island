@tool
class_name GroundCoverData extends Resource
## A small plant that only decorates the ground, like a flower. Data only.

## The model. Every mesh in it is drawn.
@export var scene: PackedScene
## Plants on 100 x 100 m where they grow at their densest.
@export_range(0, 2000, 10) var per_hectare: int = 200
@export var scale_range: Vector2 = Vector2(0.9, 1.3)
## How much of the island has any. The rest stays bare, so they stand in groups.
@export_range(0.0, 1.0, 0.05) var spread: float = 0.4
## On, it keeps to the meadows.
@export var only_meadows: bool = false
