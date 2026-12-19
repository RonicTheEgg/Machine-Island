class_name MeleeMove extends Resource
## One attack of an enemy: the animation it plays and when in it the hits land.
## Data only.

## Animation in the enemy's AnimationPlayer, for example "attack_1/attack_1".
@export var animation: StringName = &""
## Seconds into the animation, at its normal speed, when a hit lands.
@export var hit_times: PackedFloat32Array = PackedFloat32Array()
## Part of the enemy's damage that each hit does. Moves with several hits do less each.
@export_range(0.0, 2.0, 0.05) var damage_factor: float = 1.0
## Plays the animation faster or slower. The hits follow.
@export_range(0.25, 4.0, 0.05) var speed: float = 1.0
