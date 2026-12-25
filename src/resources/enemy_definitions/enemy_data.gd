class_name EnemyData extends Resource
## What a kind of enemy is like. Each enemy picks its own size, health, damage and
## skin from these ranges, from its seed, so every peer agrees. Data only.

@export var enemy_name: String = ""

@export_group("Body")
## Health of the smallest and of the largest. Bigger enemies have more.
@export var health_range: Vector2i = Vector2i(75, 120)
## Damage of a hit with bare hands, picked at random, not by size. A held tool
## does its own damage if that is more.
@export var damage_range: Vector2i = Vector2i(12, 18)
## Scale of the smallest and of the largest.
@export var scale_range: Vector2 = Vector2(0.9, 1.1)
## One is picked at random.
@export var skins: Array[Material] = []

@export_group("Movement")
## Shambling around without a target.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var walk_speed: float = 1.6
## Chasing. Players walk at 5 m/s and sprint at 8.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var run_speed: float = 6.5
@export_range(0.0, 30.0, 0.5, "suffix:rad/s") var turn_speed: float = 6.0

@export_group("Swimming")
## Chasing in deep water. Players swim at 3 m/s and sprint at 5.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var swim_speed: float = 2.5
## Deep water this long, in seconds, drowns it. It recovers on land.
@export_range(1.0, 600.0, 1.0, "suffix:s") var drown_time: float = 30.0
## Part of its damage that an attack does in the water.
@export_range(0.0, 2.0, 0.05) var swim_damage_factor: float = 0.5
## Part of its speed that an attack has in the water. Less is slower.
@export_range(0.1, 2.0, 0.05) var swim_attack_speed: float = 0.6

@export_group("Senses")
## Sees players this far, in front of it and with nothing in between.
@export_range(0.0, 200.0, 1.0, "suffix:m") var sight_range: float = 30.0
## Half the width of what it sees in front of it.
@export_range(0.0, 180.0, 1.0, "suffix:°") var sight_angle: float = 70.0
## Closer than this it notices players all around it.
@export_range(0.0, 20.0, 0.5, "suffix:m") var feel_range: float = 4.0
## How far noises carry for it, as a part of their own range.
@export_range(0.0, 4.0, 0.05) var hearing: float = 1.0
## Gives up a target it has neither seen nor heard for this long.
@export_range(0.0, 60.0, 0.5, "suffix:s") var forget_time: float = 8.0

@export_group("Fighting")
## One is picked at random for every attack.
@export var moves: Array[MeleeMove] = []
## How close the target has to be for an attack, from its feet, in metres.
@export_range(0.5, 10.0, 0.1, "suffix:m") var attack_reach: float = 2.6
## Pause after an attack before the next one.
@export_range(0.0, 10.0, 0.1, "suffix:s") var attack_rest: float = 0.6
## How long it stands shaken after a player parried it.
@export_range(0.0, 10.0, 0.1, "suffix:s") var stagger_time: float = 1.2
## With bare hands. A held tool uses its own sounds.
@export var swing_sound: SoundData
@export var hit_sound: SoundData

@export_group("Weapons")
## Tools lying this close are picked up while it wanders.
@export_range(0.0, 50.0, 0.5, "suffix:m") var pickup_range: float = 8.0

@export_group("Drops")
## Item scene dropped when it dies.
@export_file("*.tscn") var drop_scene_path: String = ""
## How many of it the smallest and the largest drop.
@export var drop_range: Vector2i = Vector2i(1, 2)
## Comes on top of that, each with its own chance.
@export var bonus_drops: Array[BonusDrop] = []
