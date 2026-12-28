class_name ItemMerger extends Node
## Merges items of the same kind that lie close together into one stack, so a
## pile of single items doesn't fill the world. Server and singleplayer only;
## ItemSync tells the other peers.

@export var item_sync: ItemSync
## This many stacks have to lie close together, full ones included. Fewer stay as
## they are.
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
	return ComponentFinder.find(node, ItemMerger) as ItemMerger

func _merge_all() -> void:
	# Sorted by kind.
	var kinds: Dictionary[ItemData, Array] = {}
	for item: RigidBody3D in item_sync.get_items():
		var interaction := InteractionComponent.find_in(item)
		if interaction == null or interaction.item_data == null:
			continue
		if item_sync.get_age(item) < min_age:
			continue
		if item.linear_velocity.length() > max_speed:
			continue
		if !kinds.has(interaction.item_data):
			kinds[interaction.item_data] = []
		kinds[interaction.item_data].append(interaction)
	for kind: ItemData in kinds:
		if kinds[kind].size() >= min_stacks:
			_merge_kind(kinds[kind])

# Biggest stacks first, so piles grow instead of wandering around. Full ones only
# count towards min_stacks.
func _merge_kind(stacks: Array) -> void:
	stacks.sort_custom(func(a: InteractionComponent, b: InteractionComponent) -> bool: return a.quantity > b.quantity)
	var used: Dictionary[InteractionComponent, bool] = {}
	for stack: InteractionComponent in stacks:
		if used.has(stack) or _is_full(stack):
			continue
		var near: Array[RigidBody3D] = []
		var full_count := 0
		for other: InteractionComponent in stacks:
			if other == stack or used.has(other) or other.parent.global_position.distance_to(stack.parent.global_position) > radius:
				continue
			if _is_full(other):
				full_count += 1
			else:
				near.append(other.parent as RigidBody3D)
		if near.is_empty() or near.size() + full_count + 1 < min_stacks:
			continue
		used[stack] = true
		for item: RigidBody3D in near:
			used[InteractionComponent.find_in(item)] = true
		item_sync.merge_items(stack.parent as RigidBody3D, near)

func _is_full(stack: InteractionComponent) -> bool:
	return stack.quantity >= stack.item_data.stack_size
