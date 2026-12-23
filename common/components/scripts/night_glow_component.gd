class_name NightGlowComponent extends OmniLight3D
## A soft light around whoever has it, so they can be seen at night. Place it
## under the visual model, above the head. Every peer by itself, visual only: it
## follows the level's clock, so nothing is synced.

## Brightness in the middle of the night.
@export_range(0.0, 4.0, 0.05) var glow_energy: float = 0.6

var _clock: DayNightComponent = null

func _ready() -> void:
	light_energy = 0.0
	visible = false
	Settings.graphics_changed.connect(_apply_settings)
	_apply_settings()

func _process(_delta: float) -> void:
	# The level can load after its players, and can change.
	if !is_instance_valid(_clock):
		_clock = DayNightComponent.find_for(self)
	var darkness := 1.0 - _clock.get_daylight() if _clock else 0.0
	light_energy = glow_energy * darkness
	visible = darkness > 0.0

# The player's light distance: it fades out over the last quarter.
func _apply_settings() -> void:
	distance_fade_begin = Settings.graphics.light_distance
	distance_fade_length = Settings.graphics.light_distance * 0.33

static func find_in(node: Node) -> NightGlowComponent:
	return ComponentFinder.find(node, NightGlowComponent) as NightGlowComponent
