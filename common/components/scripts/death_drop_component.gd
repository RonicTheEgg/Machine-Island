class_name DeathDropComponent extends Node
## Scatters the player's items around its body when it dies, unless the host
## keeps inventories. Owning peer, because only it knows its inventory; each
## stack goes through the normal drop, which the server spawns.

@export var parent: Player
@export var death: DeathComponent
@export var inventory: InventoryComponent
## Pause between two stacks. All at once would go over the relay's limit.
@export_range(0.02, 1.0, 0.01, "suffix:s") var interval: float = 0.1
@export var throw_speed: float = 2.5
@export var throw_up: float = 4.0
## Where the items come out, above the player's feet, in metres.
@export var drop_height: float = 1.0

var _stacks: Array[InventorySlot] = []
var _wait_left: float = 0.0
var _body_position: Vector3 = Vector3.ZERO

func _ready() -> void:
	set_process(false)
	if !parent or !death or !inventory:
		push_error("death drop component is missing a reference")
		return
	if parent.is_local:
		death.died.connect(_on_died)

# Goes on after a quick respawn, at the place where the body was.
func _process(delta: float) -> void:
	if parent.is_dead:
		_body_position = parent.global_position
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_wait_left = interval
	var stack: InventorySlot = _stacks.pop_front()
	var direction := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var velocity := direction * throw_speed * randf_range(0.5, 1.0) + Vector3.UP * throw_up
	inventory.drop_at(stack.item_data, stack.quantity, stack.durability, _body_position + Vector3.UP * drop_height, velocity)
	set_process(!_stacks.is_empty())

static func find_in(node: Node) -> DeathDropComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is DeathDropComponent:
			return child as DeathDropComponent
	return null

func _on_died(drops_items: bool) -> void:
	if !drops_items:
		return
	_body_position = parent.global_position
	_stacks.append_array(inventory.take_all())
	_wait_left = interval
	set_process(!_stacks.is_empty())
