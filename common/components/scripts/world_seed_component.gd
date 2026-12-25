class_name WorldSeedComponent extends Node
## Gives everything that is generated in a level the same seed. Place it in the
## level. Every peer; LevelManager calls it before the level enters the tree, so
## the world is only built once. Seed 0 is the island the editor shows.

@export var terrain: Terrain
@export var rock_field: RockFieldComponent
@export var loot_field: LootFieldComponent
@export var grave_field: GraveFieldComponent
@export var forage_field: ForageFieldComponent
@export var statue_field: StatueFieldComponent

static func find_in(node: Node) -> WorldSeedComponent:
	return ComponentFinder.find(node, WorldSeedComponent) as WorldSeedComponent

## Every peer. Must be the same number everywhere, from 0 to GameRules.MAX_SEED.
func apply(world_seed: int) -> void:
	if !terrain or !terrain.shape or !rock_field or !loot_field or !grave_field or !forage_field or !statue_field:
		push_error("world seed component is missing a reference")
		return
	# A copy, because the shape's file keeps the original.
	var shape := terrain.shape.duplicate() as IslandShape
	shape.island_seed = world_seed
	terrain.shape = shape
	if terrain.isolated_islands:
		var islands := terrain.isolated_islands.duplicate() as IsolatedIslands
		islands.island_seed = world_seed
		terrain.isolated_islands = islands
	terrain.tree_seed = world_seed
	terrain.grass_seed = world_seed
	statue_field.statue_seed = world_seed
	rock_field.rock_seed = world_seed
	loot_field.loot_seed = world_seed
	grave_field.grave_seed = world_seed
	forage_field.forage_seed = world_seed
