class_name ItemMerger extends Node
## Merges items of the same kind that lie close together into one stack, so a
## pile of single items doesn't fill the world. Server and singleplayer only;
## ItemSync tells the other peers.

@export var item_sync: ItemSync
## This many stacks have to lie close together. Fewer stay as they are.
@export_range(2, 20) var min_stacks: int = 3
## How close, in metres from the stack they merge into.
@export var radius: float = 2.0
## Time between two looks at the items.
@export_range(0.05, 5.0, 0.05, "suffix:s") var interval: float = 0.25
## Items faster than this are still flying, in m/s.
@export var max_speed: float = 1.5
## Younger items stay separate, so you see what you drop.
@export_range(0.0, 10.0, 0.1, "suffix:s") var min_age: float = 0.6

var _wait_left: float = 0.0

func _ready() -> void:
	if !item_sync:
		push_error("item merger is missing its item sync")
		set_physics_process(false)

func _physics_process(delta: float) -> void:
	_wait_left -= delta
	if _wait_left > 0.0:
		return
	_wait_left = interval
	if NetworkHandler.using_multiplayer and !multiplayer.is_server():
		return
	_merge_all()

static func find_in(node: Node) -> ItemMerger:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is ItemMerger:
			return child as ItemMerger
	return null

func _merge_all() -> void:
	# Only stacks with room left, sorted by kind.
	var kinds: Dictionary[ItemData, Array] = {}
	for item: RigidBody3D in item_sync.get_items():
		var interaction := InteractionComponent.find_in(item)
		if interaction == null or interaction.item_data == null:
			continue
		if item_sync.get_age(item) < min_age:
			continue
		if interaction.quantity >= interaction.item_data.stack_size or item.linear_velocity.length() > max_speed:
			continue
		if !kinds.has(interaction.item_data):
			kinds[interaction.item_data] = []
		kinds[interaction.item_data].append(interaction)
	for kind: ItemData in kinds:
		if kinds[kind].size() >= min_stacks:
			_merge_kind(kinds[kind])

# Biggest stacks first, so piles grow instead of wandering around.
func _merge_kind(stacks: Array) -> void:
	stacks.sort_custom(func(a: InteractionComponent, b: InteractionComponent) -> bool: return a.quantity > b.quantity)
	var used: Dictionary[InteractionComponent, bool] = {}
	for stack: InteractionComponent in stacks:
		if used.has(stack):
			continue
		var near: Array[RigidBody3D] = []
		for other: InteractionComponent in stacks:
			if other != stack and !used.has(other) and other.parent.global_position.distance_to(stack.parent.global_position) <= radius:
				near.append(other.parent as RigidBody3D)
		if near.size() + 1 < min_stacks:
			continue
		used[stack] = true
		for item: RigidBody3D in near:
			used[InteractionComponent.find_in(item)] = true
		item_sync.merge_items(stack.parent as RigidBody3D, near)
