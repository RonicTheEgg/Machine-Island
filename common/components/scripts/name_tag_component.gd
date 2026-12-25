class_name NameTagComponent extends Label3D
## The player's name above its head, in its color, or red while it is knocked.
## Fades out with distance and shows through walls. Every peer, visual only; the
## name comes from PlayerRoster.

@export var overhead: OverheadComponent
@export var knocked_color: Color = Color("ff3b30")

var _roster: PlayerRoster = null
var _color: Color = Color.WHITE

func _ready() -> void:
	text = ""
	set_process(false)
	if !overhead:
		push_error("name tag component has no overhead component")
		return
	if !overhead.is_used():
		return
	_roster = PlayerRoster.find_for(self)
	if _roster:
		_roster.changed.connect(_update_name)
		_update_name()
		set_process(true)

func _process(_delta: float) -> void:
	visible = !overhead.parent.is_dead
	modulate = knocked_color if overhead.parent.is_knocked else _color

static func find_in(node: Node) -> NameTagComponent:
	return ComponentFinder.find(node, NameTagComponent) as NameTagComponent

# The name can arrive after the player.
func _update_name() -> void:
	var info := _roster.get_info(overhead.parent.name.to_int())
	text = info.player_name if info else ""
	_color = info.get_color() if info else Color.WHITE
