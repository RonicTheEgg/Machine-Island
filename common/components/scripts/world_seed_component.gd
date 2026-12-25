class_name WorldSeedComponent extends Node
## Gives everything that is generated in a level the same seed. Place it in the
## level. Every peer; LevelManager calls it before the level enters the tree, so
## the world is only built once. Seed 0 is the island the editor shows.

@export var terrain: Terrain
@export var rock_field: RockFieldComponent
@export var loot_field: LootFieldComponent
@export var grave_field: GraveFieldComponent

static func find_in(node: Node) -> WorldSeedComponent:
	return ComponentFinder.find(node, WorldSeedComponent) as WorldSeedComponent

## Every peer. Must be the same number everywhere, from 0 to GameRules.MAX_SEED.
func apply(world_seed: int) -> void:
	if !terrain or !terrain.noise or !rock_field or !loot_field or !grave_field:
		push_error("world seed component is missing a reference")
		return
	# A copy, because the level's scene file keeps the original.
	var noise := terrain.noise.duplicate() as FastNoiseLite
	noise.seed = world_seed
	terrain.noise = noise
	terrain.tree_seed = world_seed
	terrain.grass_seed = world_seed
	rock_field.rock_seed = world_seed
	loot_field.loot_seed = world_seed
	grave_field.grave_seed = world_seed
