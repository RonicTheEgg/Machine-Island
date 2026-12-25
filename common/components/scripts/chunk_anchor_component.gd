class_name ChunkAnchorComponent extends Node
## Keeps the ground around its parent solid on the server. Trees, rocks, graves and
## containers only exist near each peer's own camera, so without this zombies and
## items near a far away player would go through them. Place it on every player.
## Only does something on the server, for players of other peers.

const GROUP: StringName = &"chunk_anchor"

@export var parent: Node3D
## Chunks with their middle in this distance are built. The chunks are 32 m wide.
@export_range(20.0, 200.0, 4.0, "suffix:m") var distance: float = 64.0

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if !parent:
		push_error("chunk anchor component is missing its parent")

static func find_in(node: Node) -> ChunkAnchorComponent:
	return ComponentFinder.find(node, ChunkAnchorComponent) as ChunkAnchorComponent

## Every anchor in the scene that needs its surroundings on this peer.
static func get_active(tree: SceneTree) -> Array[ChunkAnchorComponent]:
	var active: Array[ChunkAnchorComponent] = []
	for node: Node in tree.get_nodes_in_group(GROUP):
		var anchor := node as ChunkAnchorComponent
		if anchor and anchor.is_active():
			active.append(anchor)
	return active

func is_active() -> bool:
	return parent != null and NetworkHandler.using_multiplayer and multiplayer.is_server() and !parent.is_multiplayer_authority()
