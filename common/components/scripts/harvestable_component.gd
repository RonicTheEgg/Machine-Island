class_name HarvestableComponent extends Node
## Marks a collision body as something tools can harvest, and holds the id that
## is the same for it on every peer. Put it under the body, so whatever hits the
## body can find it.

## Tree: chunk x, chunk y and index in the chunk, set by Terrain. Rock: see
## RockFieldComponent, which sets it. Set when the object is built.
var id: Vector3i = Vector3i.ZERO

static func find_in(node: Node) -> HarvestableComponent:
	return ComponentFinder.find(node, HarvestableComponent) as HarvestableComponent
