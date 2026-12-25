@tool
class_name FarTreesComponent extends Node
## Draws the trees that are too far away to exist as real ones, so forests can be
## seen from across the island. Only a picture: no collision, no shadows. Place it
## under the Terrain. Editor and every peer; follows the terrain's trees, so nothing
## is synced.

const CHUNK_ROOT: String = "FarTreeChunks"
const CELLS_PER_FRAME: int = 16
## Below 1 the tree's simplest model is used sooner.
const LOD_BIAS: float = 0.1

@export var terrain: Terrain
## Trees beyond this are not drawn at all.
@export_range(100.0, 2000.0, 50.0, "suffix:m") var view_distance: float = 1300.0:
	set(value):
		view_distance = value
		for chunk: MultiMeshInstance3D in _chunks.values():
			chunk.visibility_range_end = view_distance

var _chunks: Dictionary[Vector2i, MultiMeshInstance3D] = {}
# Cells that still have to be built, the next one last.
var _waiting: Array[Vector2i] = []
var _mesh: Mesh = null
var _mesh_transform: Transform3D = Transform3D.IDENTITY

func _ready() -> void:
	if !terrain:
		push_error("far trees component is missing its terrain")
		set_process(false)
		return
	terrain.trees_changed.connect(rebuild)
	terrain.tree_chunk_built.connect(_set_shown.bind(false))
	terrain.tree_chunk_freed.connect(_set_shown.bind(true))
	terrain.tree_removed.connect(_hide_tree)
	rebuild()

func _process(_delta: float) -> void:
	if _waiting.is_empty() or !terrain.shape:
		return
	var root := terrain.get_node_or_null(CHUNK_ROOT) as Node3D
	if !root:
		root = Node3D.new()
		root.name = CHUNK_ROOT
		terrain.add_child(root)
	for i: int in mini(CELLS_PER_FRAME, _waiting.size()):
		_build_chunk(root, _waiting.pop_back())

static func find_in(node: Node) -> FarTreesComponent:
	return ComponentFinder.find(node, FarTreesComponent) as FarTreesComponent

## Drops all far trees and builds them again over the next seconds, nearest first.
func rebuild() -> void:
	_chunks.clear()
	_waiting.clear()
	terrain.clear_chunks(CHUNK_ROOT)
	if !_find_mesh():
		return
	var cells := int(Terrain.MAP_SIZE / Terrain.TREE_CHUNK_SIZE)
	for y: int in cells:
		for x: int in cells:
			_waiting.append(Vector2i(x, y))
	var center := terrain.get_stream_center()
	_waiting.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return terrain.chunk_center(a, Terrain.TREE_CHUNK_SIZE).distance_squared_to(center) \
			> terrain.chunk_center(b, Terrain.TREE_CHUNK_SIZE).distance_squared_to(center))

## True once every far tree is built.
func is_done() -> bool:
	return _waiting.is_empty()

# The far trees look like the real ones: same mesh, same material.
func _find_mesh() -> bool:
	_mesh = null
	if !terrain.tree_scene:
		return false
	var tree := terrain.tree_scene.instantiate()
	for node: Node in tree.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.mesh and !_mesh:
			_mesh = instance.mesh
			_mesh_transform = instance.transform
	tree.free()
	return _mesh != null

func _build_chunk(root: Node3D, cell: Vector2i) -> void:
	var transforms := terrain.get_tree_transforms(cell)
	if transforms.is_empty():
		return
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.mesh = _mesh
	trees.instance_count = transforms.size()
	for i: int in transforms.size():
		trees.set_instance_transform(i, transforms[i] * _mesh_transform)
	var center := terrain.chunk_center(cell, Terrain.TREE_CHUNK_SIZE)
	var chunk := MultiMeshInstance3D.new()
	chunk.name = "chunk_%d_%d" % [cell.x, cell.y]
	chunk.position = Vector3(center.x, 0.0, center.y)
	chunk.multimesh = trees
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.lod_bias = LOD_BIAS
	chunk.visibility_range_end = view_distance
	chunk.visible = !terrain.has_tree_chunk(cell)
	root.add_child(chunk)
	_chunks[cell] = chunk
	for i: int in transforms.size():
		var id := Vector3i(cell.x, cell.y, i)
		if terrain.is_tree_removed(id):
			_hide_tree(id)

func _set_shown(cell: Vector2i, shown: bool) -> void:
	var chunk: MultiMeshInstance3D = _chunks.get(cell)
	if is_instance_valid(chunk):
		chunk.visible = shown

func _hide_tree(id: Vector3i) -> void:
	var chunk: MultiMeshInstance3D = _chunks.get(Vector2i(id.x, id.y))
	if is_instance_valid(chunk):
		chunk.multimesh.set_instance_transform(id.z, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
