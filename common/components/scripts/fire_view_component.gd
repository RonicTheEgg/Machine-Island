class_name FireViewComponent extends Node
## The flames, light and crackle of a fire. Every peer, only looks and sound;
## follows FuelComponent.

@export var fuel: FuelComponent
@export var flames: CPUParticles3D
@export var light: OmniLight3D
@export var light_energy: float = 2.5
## How much the light flickers, as a part of its energy.
@export_range(0.0, 1.0, 0.05) var flicker: float = 0.2
## The fire dies down over its last seconds.
@export_range(0.0, 120.0, 1.0, "suffix:s") var fade_time: float = 20.0
## Loops while it burns. Optional.
@export var burn_sound: SoundData

var _loop: LoopSound = null
var _time: float = 0.0

func _ready() -> void:
	if !fuel or !flames or !light:
		push_error("fire view component is missing a reference")
		set_process(false)
		return
	if burn_sound and burn_sound.stream:
		_loop = LoopSound.create_3d(burn_sound, flames, Vector3.ZERO)
	fuel.lit_changed.connect(_show_lit)
	_show_lit(fuel.is_lit())

func _process(delta: float) -> void:
	_time += delta
	var strength := clampf(fuel.time_left / maxf(fade_time, 0.01), 0.35, 1.0)
	# Two waves that don't line up look irregular enough.
	var wave := 0.6 * sin(_time * 9.0) + 0.4 * sin(_time * 23.0)
	light.light_energy = light_energy * strength * (1.0 + flicker * wave)

static func find_in(node: Node) -> FireViewComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is FireViewComponent:
			return child as FireViewComponent
	return null

func _show_lit(is_lit: bool) -> void:
	flames.emitting = is_lit
	light.visible = is_lit
	set_process(is_lit)
	if _loop:
		_loop.set_level(1.0 if is_lit else 0.0)
