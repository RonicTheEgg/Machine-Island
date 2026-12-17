class_name KnockControlsComponent extends Node
## Reads the knocked player's own keys: hold interact to give up, jump to break
## free from a carrier. Owning peer only; KnockComponent asks the server.

@export var parent: Player
@export var knock: KnockComponent
## How long interact has to be held to give up.
@export_range(0.5, 10.0, 0.1, "suffix:s") var give_up_time: float = 3.0

## Owning peer. How far along giving up is, 0 to 1, for the HUD.
var give_up_progress: float = 0.0

# Only a press while down starts a hold, so a key held from before doesn't count.
var _is_holding: bool = false

func _ready() -> void:
	if !parent or !knock:
		push_error("knock controls component is missing a reference")
		set_process(false)
		return
	set_process(parent.is_local)

func _process(delta: float) -> void:
	if !knock.is_down() or parent.is_inventory_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_stop_holding()
		return
	if knock.carrier != null and Input.is_action_just_pressed("jump"):
		knock.request_struggle()
	if Input.is_action_just_pressed("interact"):
		_is_holding = true
	if !_is_holding or !Input.is_action_pressed("interact"):
		_stop_holding()
		return
	give_up_progress += delta / give_up_time
	if give_up_progress >= 1.0:
		_stop_holding()
		knock.request_give_up()

static func find_in(node: Node) -> KnockControlsComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is KnockControlsComponent:
			return child as KnockControlsComponent
	return null

func _stop_holding() -> void:
	_is_holding = false
	give_up_progress = 0.0
