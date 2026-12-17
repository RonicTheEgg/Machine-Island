class_name KnockShapeComponent extends Node
## Lowers the player's capsule to the lying body while it is knocked, and turns
## collision off while it is carried. Every peer, so others aim at and bump into
## the body where it lies.

@export var parent: Player
@export var knock: KnockComponent
@export var collision_shape: CollisionShape3D
## Height of the capsule while knocked, in metres.
@export var knocked_height: float = 1.2

var _standing_height: float = 0.0
var _standing_position: Vector3 = Vector3.ZERO
var _layer: int = 0
var _mask: int = 0
var _capsule: CapsuleShape3D = null

func _ready() -> void:
	if !parent or !knock or !collision_shape or !(collision_shape.shape is CapsuleShape3D):
		push_error("knock shape component is missing a reference or a capsule")
		return
	# Every player shares the scene's shape, so this one gets its own.
	_capsule = collision_shape.shape.duplicate() as CapsuleShape3D
	collision_shape.shape = _capsule
	_standing_height = _capsule.height
	_standing_position = collision_shape.position
	knock.state_changed.connect(_on_state_changed)
	knock.carrier_changed.connect(_on_carrier_changed)

static func find_in(node: Node) -> KnockShapeComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is KnockShapeComponent:
			return child as KnockShapeComponent
	return null

func _on_state_changed(state: KnockComponent.State) -> void:
	if state == KnockComponent.State.DOWN:
		_capsule.height = maxf(knocked_height, _capsule.radius * 2.0)
		collision_shape.position = Vector3(_standing_position.x, _capsule.height * 0.5, _standing_position.z)
	elif state == KnockComponent.State.UP:
		_capsule.height = _standing_height
		collision_shape.position = _standing_position

func _on_carrier_changed(carrier: Player) -> void:
	# A carried body would push its carrier around.
	if carrier != null:
		_layer = parent.collision_layer
		_mask = parent.collision_mask
		parent.collision_layer = 0
		parent.collision_mask = 0
	else:
		parent.collision_layer = _layer
		parent.collision_mask = _mask
