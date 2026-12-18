class_name BlockPoseComponent extends Node
## Plays the guard and the parry over the upper body, so the legs keep walking.
## Every peer, visual only: it follows BlockComponent, so nothing is synced here.
## The local player only gets the fists, because BlockViewComponent moves its arms
## and the clips would bend the head into the first-person camera.

const PARRY_ANIMATION: StringName = &"parry/parry"

@export var parent: Player
@export var block: BlockComponent
@export var tool_component: ToolComponent
@export var body_turn: BodyTurnComponent
@export var animation_tree: AnimationTree
## Seconds to raise or lower the guard.
@export var blend_time: float = 0.12
## Seconds a parry takes.
@export var parry_time: float = 0.45

var _amount: float = 0.0
var _parry_left: float = 0.0

func _ready() -> void:
	if !parent or !block or !tool_component or !body_turn or !animation_tree:
		push_error("block pose component is missing a reference")
		set_process(false)
		return
	if parent.is_local:
		_keep_only_hands()
	block.state_changed.connect(_on_state_changed)
	block.hit_parried.connect(_play_parry)

func _process(delta: float) -> void:
	_parry_left = maxf(_parry_left - delta, 0.0)
	var goal := 1.0 if block.is_guarding() else 0.0
	_amount = move_toward(_amount, goal, delta / maxf(blend_time, 0.01))
	animation_tree["parameters/Block/blend_amount"] = _amount
	if goal > 0.0:
		# In first person both hands close around the handle, like two fists.
		var opens_hand := tool_component.has_tool() and !parent.is_local
		animation_tree["parameters/BlockTool/blend_amount"] = 1.0 if opens_hand else 0.0
		# The guard goes where the player looks.
		body_turn.face_look(blend_time)

static func find_in(node: Node) -> BlockPoseComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is BlockPoseComponent:
			return child as BlockPoseComponent
	return null

# The tree is shared by every player in the scene, so the local one gets a copy.
func _keep_only_hands() -> void:
	var tree := animation_tree.tree_root.duplicate(true) as AnimationNodeBlendTree
	for node_name: StringName in [&"Block", &"Parry"]:
		var node := tree.get_node(node_name)
		var paths: Array = node.get("filters")
		for path: NodePath in paths:
			if !path.get_concatenated_subnames().contains("Hand"):
				node.set_filter_path(path, false)
	animation_tree.tree_root = tree

func _on_state_changed(state: BlockComponent.State) -> void:
	if state == BlockComponent.State.TAPPED:
		_play_parry()

# A tap that hits something is one movement, not two.
func _play_parry() -> void:
	if _parry_left > 0.0 or !animation_tree.has_animation(PARRY_ANIMATION):
		return
	_parry_left = parry_time
	var animation := animation_tree.get_animation(PARRY_ANIMATION)
	animation_tree["parameters/ParrySpeed/scale"] = animation.length / parry_time
	animation_tree["parameters/Parry/request"] = AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
