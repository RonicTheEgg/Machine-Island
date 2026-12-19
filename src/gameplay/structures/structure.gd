class_name Structure extends StaticBody3D
## Something players built. Holds what its components share; the components do the
## work. EntitySpawner sets entity_spawner before it enters the tree, on every peer.

## What it is and what it cost.
@export var data: BuildData

var entity_spawner: EntitySpawner = null
