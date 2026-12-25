@tool
class_name GroundCoverComponent extends Node
## Flowers around the camera. Only a picture: no collision, nothing
## to pick. Place it under the Terrain. Editor and every peer; generated from the
## world seed, so nothing is synced.

const CHUNK_ROOT: String = "GroundCoverChunks"
const CHUNK_SIZE: float = 32.0
const UPDATE_INTERVAL: float = 0.15
const CHUNKS_PER_UPDATE: int = 1
const FADE_MARGIN: float = 8.0
## Size of the groups they stand in: smaller is bigger groups.
const GROUP_FREQUENCY: float = 0.02

@export var terrain: Terrain
@export var plants: Array[GroundCoverData] = []:
	set(value):
		plants = value
		_models.clear()
		rebuild()
@export var cover_seed: int = 0:
	set(value):
		cover_seed = value
		rebuild()
@export_range(20.0, 200.0, 5.0, "suffix:m") var view_distance: float = 80.0:
	set(value):
		view_distance = value
		rebuild()
## Times what the plants say. A graphics setting.
@export_range(0.0, 3.0, 0.05) var density: float = 1.0:
	set(value):
		density = value
		rebuild()

# The meshes of every kind, each with its place in the model.
var _models: Dictionary[GroundCoverData, Array] = {}
var _update_timer: float = 0.0

func _ready() -> void:
	if !terrain:
		push_error("ground cover component is missing its terrain")
		set_process(false)
		return
	terrain.shape_changed.connect(rebuild)

func _process(delta: float) -> void:
	_update_timer += delta
	if _update_timer < UPDATE_INTERVAL or !terrain.shape or plants.is_empty():
		return
	_update_timer = 0.0
	terrain.stream_chunks(CHUNK_ROOT, CHUNK_SIZE, view_distance + CHUNK_SIZE * 0.5, CHUNKS_PER_UPDATE, _build_chunk, false)

static func find_in(node: Node) -> GroundCoverComponent:
	return ComponentFinder.find(node, GroundCoverComponent) as GroundCoverComponent

## Drops everything, so it is built again with the current settings.
func rebuild() -> void:
	if is_node_ready() and terrain:
		terrain.clear_chunks(CHUNK_ROOT)

func _build_chunk(root: Node3D, cell: Vector2i) -> void:
	var center := terrain.chunk_center(cell, CHUNK_SIZE)
	# Even an empty chunk gets a node, so it isn't rebuilt every update.
	var chunk := Node3D.new()
	chunk.name = "chunk_%d_%d" % [cell.x, cell.y]
	chunk.position = Vector3(center.x, terrain.get_height(center.x, center.y), center.y)
	root.add_child(chunk)
	for kind: int in plants.size():
		if !plants[kind] or !plants[kind].scene:
			continue
		var spots := _get_spots(kind, cell, chunk.position)
		if !spots.is_empty():
			for part: Array in _get_model(plants[kind]):
				_add_plants(chunk, part[0], part[1], spots)

# Where one kind stands in a chunk, relative to its node.
func _get_spots(kind: int, cell: Vector2i, center: Vector3) -> Array[Transform3D]:
	var data := plants[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector4i(cell.x, cell.y, cover_seed, kind))
	var groups := FastNoiseLite.new()
	groups.seed = hash(Vector2i(cover_seed, kind)) & 0x7fffffff
	groups.frequency = GROUP_FREQUENCY
	var spots: Array[Transform3D] = []
	var half := CHUNK_SIZE / 2.0
	for i: int in int(data.per_hectare * density * CHUNK_SIZE * CHUNK_SIZE / 10000.0 + rng.randf()):
		var x := center.x + rng.randf_range(-half, half)
		var z := center.z + rng.randf_range(-half, half)
		var size := rng.randf_range(data.scale_range.x, data.scale_range.y)
		var yaw := rng.randf() * TAU
		# The noise is mostly within half of its range.
		if groups.get_noise_2d(x, z) + 0.5 > data.spread:
			continue
		var height := terrain.get_height(x, z)
		if height < terrain.get_land_floor() or height > terrain.grass_max_height:
			continue
		if data.only_meadows and terrain.shape.get_tree_share(x, z) > 0.5:
			continue
		if terrain.get_normal(x, z).y < terrain.grass_min_flatness:
			continue
		spots.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(x, height, z) - center))
	return spots

func _add_plants(chunk: Node3D, mesh: Mesh, place: Transform3D, spots: Array[Transform3D]) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = spots.size()
	for i: int in spots.size():
		multimesh.set_instance_transform(i, spots[i] * place)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = view_distance
	instance.visibility_range_end_margin = FADE_MARGIN
	instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	chunk.add_child(instance)

func _get_model(data: GroundCoverData) -> Array:
	if !_models.has(data):
		var parts: Array = []
		var model := data.scene.instantiate() as Node3D
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var instance := node as MeshInstance3D
			var place := instance.transform
			var above := instance.get_parent() as Node3D
			while above and above != model:
				place = above.transform * place
				above = above.get_parent() as Node3D
			parts.append([instance.mesh, place])
		model.free()
		_models[data] = parts
	return _models[data]
