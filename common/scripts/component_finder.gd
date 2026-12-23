class_name ComponentFinder extends Object
## Finds a component by its type under a node. Every component's find_in() uses it.
## Components sit right under their entity or in its Components node, so those are
## searched first; only then the whole subtree (models included), which is slow.

## The first node under node that is a type, or null. type is a class_name script.
static func find(node: Node, type: Script) -> Node:
	if node == null:
		return null
	for child: Node in node.get_children():
		if is_instance_of(child, type):
			return child
	var folder := node.get_node_or_null(^"Components")
	if folder:
		for child: Node in folder.get_children():
			if is_instance_of(child, type):
				return child
	for child: Node in node.find_children("*", "", true, false):
		if is_instance_of(child, type):
			return child
	return null
