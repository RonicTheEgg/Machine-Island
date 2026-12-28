class_name BuildComponent extends Node
## Places structures: the build key shows a ghost on the ground or the water ahead
## and goes on to the next build, attack places it and the block key cancels.
## Owning peer: the ghost and the checks for the prompt.
## Server: checks the spot again, takes the materials and spawns the structure.

const _GHOST_OK: Color = Color(0.35, 0.8, 1.0, 0.6)
const _GHOST_BAD: Color = Color(1.0, 0.3, 0.25, 0.6)
## How long a message stays after the ghost couldn't be shown, in seconds.
const _MESSAGE_TIME: float = 2.5
## Extra distance the server accepts for a build on the water, for lag.
const _WATER_SLACK: float = 3.0

@export var parent: Player
@export var inventory: InventoryComponent
@export var inventory_sync: InventorySyncComponent
@export var camera: Camera3D
## What can be built. The build key goes through them in this order. The server is
## told the number in this list.
@export var builds: Array[BuildData] = []
## How far from the camera the ghost can stand.
@export_range(1.0, 20.0, 0.1, "suffix:m") var reach: float = 6.0
## Distance the server accepts, from the player's feet. On the water it is
## BuildData.water_reach plus some for lag.
@export_range(1.0, 30.0, 0.1, "suffix:m") var server_reach: float = 9.0
@export var place_sound: SoundData
## Your own, when it can't go there.
@export var invalid_sound: SoundData

## Owning peer. For the prompt: what is wrong with the spot, or empty.
var problem: String = ""
## Owning peer. Shown for a moment after the build key did nothing.
var message: String = ""

# Owning peer. The number in builds of the ghost or the message.
var _index: int = 0
var _ghost: Node3D = null
var _ghost_material: StandardMaterial3D = null
var _spot: Vector3 = Vector3.INF
var _message_left: float = 0.0

func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if !parent or !inventory or !inventory_sync or !camera or builds.is_empty():
		push_error("build component is missing a reference")
		return
	inventory_sync.register(&"build", [TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT], _predict_place, _perform_place)
	set_process(parent.is_local)
	set_physics_process(parent.is_local)

# Owning peer.
func _process(delta: float) -> void:
	_message_left -= delta
	if _message_left <= 0.0:
		message = ""
	if !parent.is_placing:
		if Input.is_action_just_pressed("build") and _can_build():
			_open()
		return
	if _ghost == null:
		# The click that ended it must not swing or block too.
		if !Input.is_action_pressed("attack") and !Input.is_action_pressed("block"):
			parent.is_placing = false
		return
	if !_can_build() or Input.is_action_just_pressed("block"):
		_stop()
	elif Input.is_action_just_pressed("build"):
		_open_next()
	elif Input.is_action_just_pressed("attack"):
		_try_place()

# Owning peer. In the physics step, because it casts rays.
func _physics_process(_delta: float) -> void:
	if _ghost == null:
		return
	_spot = _find_water_spot(_get_build()) if _get_build().floats else _find_spot()
	_ghost.visible = _spot.is_finite()
	problem = "Too far away"
	if !_spot.is_finite():
		return
	problem = _get_problem(_get_build(), _spot, parent.rotation.y)
	_ghost.global_position = _spot
	_ghost.rotation.y = parent.rotation.y
	_ghost_material.albedo_color = _GHOST_OK if problem.is_empty() else _GHOST_BAD

func _exit_tree() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()

static func find_in(node: Node) -> BuildComponent:
	return ComponentFinder.find(node, BuildComponent) as BuildComponent

## Owning peer. True while the ghost is out.
func is_choosing() -> bool:
	return _ghost != null

## Owning peer. For the prompt.
func get_build_name() -> String:
	return _get_build().build_name

## Owning peer. For the prompt: what the build key shows next, or empty.
func get_next_name() -> String:
	var next := _index + 1
	return builds[next].build_name if next < builds.size() and inventory.has_items(builds[next].costs) else ""

func _get_build() -> BuildData:
	return builds[_index]

func _can_build() -> bool:
	if parent.is_inventory_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	return parent.can_use_tools() and !parent.is_riding and !parent.is_blocking and !parent.is_staggered

# Shows the first build there are materials for. Without any it says what one needs,
# and the next one when the key is pressed again while the message shows.
func _open() -> void:
	if !message.is_empty():
		_show(wrapi(_index + 1, 0, builds.size()))
		return
	for i: int in builds.size():
		if inventory.has_items(builds[i].costs):
			_show(i)
			return
	_show(0)

# After the last one the ghost goes away.
func _open_next() -> void:
	_stop()
	if _index + 1 < builds.size():
		_show(_index + 1)

# The ghost, or what it needs.
func _show(index: int) -> void:
	_index = index
	var build := _get_build()
	if !inventory.has_items(build.costs):
		message = "%s needs %s" % [build.build_name, build.get_cost_text()]
		_message_left = _MESSAGE_TIME
		_play_invalid()
		return
	message = ""
	problem = "Too far away"
	_spot = Vector3.INF
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Grass would hide it.
	_ghost_material.no_depth_test = true
	_ghost_material.albedo_color = _GHOST_BAD
	_ghost = Node3D.new()
	_ghost.visible = false
	var model := build.preview.instantiate() as Node3D
	model.scale = Vector3.ONE * build.preview_scale
	_ghost.add_child(model)
	for mesh: Node in _ghost.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = _ghost_material
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.level_manager.effect_root.add_child(_ghost)
	parent.is_placing = true

# is_placing stays on until the mouse buttons are up.
func _stop() -> void:
	_ghost.queue_free()
	_ghost = null

func _try_place() -> void:
	var build := _get_build()
	if !problem.is_empty() or !inventory.has_items(build.costs):
		_play_invalid()
		return
	_stop()
	inventory_sync.request(&"build", [builds.find(build), _spot, parent.rotation.y])

func _predict_place(index: int, _at: Vector3, _yaw: float) -> bool:
	return inventory.take_items(builds[index].costs)

# Server and singleplayer.
func _perform_place(index: int, at: Vector3, yaw: float) -> bool:
	if index < 0 or index >= builds.size() or !at.is_finite() or !is_finite(yaw) or !parent.can_use_tools() or parent.is_riding:
		return false
	if !inventory.has_items(builds[index].costs) or !_place(builds[index], at, yaw):
		return false
	return inventory.take_items(builds[index].costs)

func _play_invalid() -> void:
	OneShotSound.play_at(invalid_sound, parent, camera.global_position)

# Where the player looks, or the ground below the end of its reach.
func _find_spot() -> Vector3:
	var from := camera.global_position
	var to := from - camera.global_basis.z * reach
	var hit := _cast(from, to)
	if hit.is_empty():
		hit = _cast(to, to + Vector3.DOWN * reach)
	return hit.position if !hit.is_empty() else Vector3.INF

# Straight ahead on the water, as far as the player looks. It keeps room for the hull.
func _find_water_spot(build: BuildData) -> Vector3:
	var water := WaterComponent.find_for(self)
	if water == null:
		return Vector3.INF
	var look := -camera.global_basis.z
	var distance := build.water_reach.y
	if look.y < -0.01:
		var to_surface := (water.get_surface() - camera.global_position.y) / look.y
		distance = maxf(to_surface, 0.0) * Vector2(look.x, look.z).length()
	distance = clampf(distance, build.water_reach.x, build.water_reach.y)
	var spot := parent.global_position + parent.global_basis.z * distance
	spot.y = water.get_surface() + build.float_height
	return spot

func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var exclude: Array[RID] = [parent.get_rid()]
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, exclude)
	return parent.get_world_3d().direct_space_state.intersect_ray(query)

# Owning peer and server. Empty if the build can stand there. The server has no
# trees and rocks far from its own player, so it relies on the owner for those.
func _get_problem(build: BuildData, at: Vector3, yaw: float = 0.0) -> String:
	if build.floats:
		return _get_water_problem(build, at, yaw)
	var space := parent.get_world_3d().direct_space_state
	var ground := _cast(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.5)
	if ground.is_empty() or !((ground.collider as Node).get_parent() is Terrain):
		return "Needs open ground"
	if (ground.normal as Vector3).angle_to(Vector3.UP) > deg_to_rad(build.max_slope):
		return "Too steep"
	var water := WaterComponent.find_for(self)
	if water and water.get_depth(at) > -0.2:
		return "Too close to the water"
	var shape := CylinderShape3D.new()
	shape.radius = build.radius
	shape.height = 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP)
	query.collision_mask = 1 | 4
	query.exclude = [ground.rid]
	for result: Dictionary in space.intersect_shape(query, 32):
		# Items on the ground are no obstacle.
		if !(result.collider is RigidBody3D):
			return "Something is in the way"
	return ""

func _get_water_problem(build: BuildData, at: Vector3, yaw: float) -> String:
	var water := WaterComponent.find_for(self)
	if water == null or absf(at.y - water.get_surface() - build.float_height) > 0.3:
		return "Needs open water"
	for point: Vector3 in build.get_hull_points(at, yaw):
		if water.get_water_depth(point) < build.min_depth:
			return "Needs deeper water"
	var shape := BoxShape3D.new()
	shape.size = Vector3(build.hull.x * 2.0, 1.0, build.hull.y * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# From the surface up.
	query.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, water.get_surface() + 0.5, at.z))
	query.collision_mask = 1 | 4
	for result: Dictionary in parent.get_world_3d().direct_space_state.intersect_shape(query, 32):
		if !(result.collider is RigidBody3D) and !((result.collider as Node).get_parent() is Terrain):
			return "Something is in the way"
	return ""

# Server and singleplayer.
func _place(build: BuildData, at: Vector3, yaw: float) -> bool:
	var limit := build.water_reach.y + _WATER_SLACK if build.floats else server_reach
	if !parent.entity_spawner or parent.global_position.distance_to(at) > limit:
		return false
	if !_get_problem(build, at, yaw).is_empty() or parent.entity_spawner.spawn_structure(build, at, yaw) == null:
		return false
	_show_placed(build, at)
	if NetworkHandler.using_multiplayer:
		_receive_placed.rpc(builds.find(build), at)
	return true

# Every peer.
func _show_placed(build: BuildData, at: Vector3) -> void:
	OneShotSound.play_at(place_sound, parent, at)
	OneShotSound.play_at(build.place_sound, parent, at + Vector3.UP * 0.3)

# Other peers. Only a sound, so a lost packet skips one.
@rpc("any_peer", "call_remote", "unreliable")
func _receive_placed(index: int, at: Vector3) -> void:
	if multiplayer.get_remote_sender_id() == 1 and index >= 0 and index < builds.size():
		_show_placed(builds[index], at)
