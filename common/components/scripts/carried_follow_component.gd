class_name CarriedFollowComponent extends Node
## Holds a carried player in its carrier's arms. Every peer, every frame, from
## the carrier as this peer draws it, so the body never lags behind; the owner's
## position sync then has nothing to correct. Runs after VisualSmoothingComponent.
## The carrier's own first-person camera doesn't draw the body, because it would
## fill the view.

@export var parent: Player
@export var knock: KnockComponent
@export var smoothing: VisualSmoothingComponent
## Where the carried body sits, relative to the carrier: across the arms, in front
## of the chest. Matches the carry and being-carried animations.
@export var offset: Vector3 = Vector3(0.4, 0.35, 0.6)
@export_range(-180.0, 180.0, 1.0, "suffix:°") var turn: float = 75.0
## The same while the carrier swims: on the surface, towed along next to it.
@export var swim_offset: Vector3 = Vector3(1.1, 1.8, 0.2)
@export_range(-180.0, 180.0, 1.0, "suffix:°") var swim_turn: float = 0.0
## How fast the body moves between the two. Higher is faster.
@export var change_speed: float = 5.0
## Render layer (1 to 20) the body moves to while the local player carries it.
## No camera but the carrier's own leaves it out.
@export_range(1, 20) var hidden_layer: int = 20

var _carrier_smoothing: VisualSmoothingComponent = null
var _hidden_camera: Camera3D = null
# 0 in the arms, 1 towed through the water.
var _swim_amount: float = 0.0
var _layers: Dictionary[VisualInstance3D, int] = {}

func _ready() -> void:
	# After the carrier's and this player's VisualSmoothingComponent.
	process_priority = 10
	if !parent or !knock or !smoothing:
		push_error("carried follow component is missing a reference")
		set_process(false)
		return
	knock.carrier_changed.connect(_on_carrier_changed)

func _process(delta: float) -> void:
	var carrier := knock.carrier
	if carrier == null or !is_instance_valid(carrier) or parent.is_dead:
		return
	# find_in() is a recursive search, so only once per carrier.
	if !is_instance_valid(_carrier_smoothing) or _carrier_smoothing.parent != carrier:
		_carrier_smoothing = VisualSmoothingComponent.find_in(carrier)
	var carrier_transform := carrier.global_transform
	if _carrier_smoothing and _carrier_smoothing.visual:
		carrier_transform = _carrier_smoothing.visual.global_transform
	_swim_amount = lerpf(_swim_amount, 1.0 if carrier.is_swimming else 0.0, 1.0 - exp(-change_speed * delta))
	var yaw := lerpf(deg_to_rad(turn), deg_to_rad(swim_turn), _swim_amount)
	parent.global_transform = carrier_transform * Transform3D(Basis(Vector3.UP, yaw), offset.lerp(swim_offset, _swim_amount))
	parent.velocity = Vector3.ZERO
	smoothing.snap()

static func find_in(node: Node) -> CarriedFollowComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is CarriedFollowComponent:
			return child as CarriedFollowComponent
	return null

func _on_carrier_changed(carrier: Player) -> void:
	_show_to_carrier()
	_swim_amount = 1.0 if carrier != null and carrier.is_swimming else 0.0
	if carrier == null or !carrier.is_local:
		return
	_hidden_camera = parent.get_viewport().get_camera_3d()
	if _hidden_camera == null:
		return
	var bit := 1 << (hidden_layer - 1)
	for node: Node in smoothing.visual.find_children("*", "VisualInstance3D", true, false):
		var instance := node as VisualInstance3D
		_layers[instance] = instance.layers
		instance.layers = bit
	_hidden_camera.cull_mask &= ~bit

func _show_to_carrier() -> void:
	for instance: VisualInstance3D in _layers:
		if is_instance_valid(instance):
			instance.layers = _layers[instance]
	_layers.clear()
	if is_instance_valid(_hidden_camera):
		_hidden_camera.cull_mask |= 1 << (hidden_layer - 1)
	_hidden_camera = null
