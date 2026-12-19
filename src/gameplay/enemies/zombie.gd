class_name Zombie extends CharacterBody3D
## A zombie. Holds what its components share; the components do the work. The
## server simulates it and every peer shows it. EntitySpawner sets spawn_seed,
## level_manager and entity_spawner before it enters the tree.

## What this kind of enemy is like.
@export var data: EnemyData

## Every peer, the same on all of them. The size, health, damage and look come from it.
var spawn_seed: int = 0
## Every peer. 0 for the smallest, 1 for the largest. Set by BodyVariationComponent.
var size: float = 0.5
## Every peer. Set by ZombieBrainComponent.
var is_dead: bool = false
## Every peer. True while it floats in deep water. Set by ZombieSwimComponent.
var is_swimming: bool = false
var level_manager: LevelManager = null
var entity_spawner: EntitySpawner = null
