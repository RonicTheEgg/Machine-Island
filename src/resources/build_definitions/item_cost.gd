class_name ItemCost extends Resource
## One kind of item that building something costs, and how many.

@export var item: ItemData
@export_range(1, 999) var amount: int = 1
