class_name GraphicsSettings extends Resource
## Every graphics option the game has, with presets. The Settings autoload holds
## the current ones, saves them and applies them; a settings menu only has to
## change these values and call Settings.apply_graphics() and Settings.save().
## High is how the game was made to look. Local to each player, never synced.

enum Preset {
	LOW,
	MEDIUM,
	HIGH,
	ULTRA,
	## Changed by hand after picking a preset.
	CUSTOM,
}

enum Quality {
	OFF,
	LOW,
	MEDIUM,
	HIGH,
	ULTRA,
}

enum AntiAliasing {
	OFF,
	FXAA,
	MSAA_2X,
	MSAA_4X,
	TAA,
}

enum Upscaler {
	BILINEAR,
	FSR1,
	FSR2,
}

@export var preset: Preset = Preset.HIGH

@export_group("Display")
@export var vsync: bool = true
## 0 is no limit.
@export_range(0, 500, 1, "suffix:fps") var max_fps: int = 0
## Part of the screen resolution the 3D world is drawn at, then scaled up.
@export_range(0.5, 1.0, 0.05) var render_scale: float = 1.0
## How a render scale below 1 is scaled up.
@export var upscaler: Upscaler = Upscaler.FSR1
@export var anti_aliasing: AntiAliasing = AntiAliasing.MSAA_2X

@export_group("Lighting")
## Sun and moon shadows. OFF has none.
@export var shadow_quality: Quality = Quality.HIGH
## How far from the camera shadows are drawn.
@export_range(20.0, 400.0, 5.0, "suffix:m") var shadow_distance: float = 100.0
## Screen-space ambient occlusion: darker corners and contact shadows.
@export var ambient_occlusion: bool = false
## Screen-space indirect light: light bouncing off nearby surfaces.
@export var indirect_light: bool = true
## Screen-space reflections, mostly on the sea.
@export var reflections: bool = true
@export var glow: bool = true
@export var volumetric_fog: bool = true
## Ray-marching steps for the clouds and the size of the sky's lighting map.
@export var cloud_quality: Quality = Quality.HIGH
## Lights of players, zombies and fires fade out beyond this.
@export_range(10.0, 200.0, 5.0, "suffix:m") var light_distance: float = 60.0

@export_group("World")
## Times the level's own grass density.
@export_range(0.1, 3.0, 0.05) var grass_density: float = 1.0
@export_range(20.0, 200.0, 5.0, "suffix:m") var grass_distance: float = 80.0
## Real trees up to here, simple ones without shadows beyond it.
@export_range(60.0, 400.0, 10.0, "suffix:m") var tree_distance: float = 160.0
## No trees at all beyond this.
@export_range(200.0, 1500.0, 50.0, "suffix:m") var far_tree_distance: float = 1300.0

## Sets every value to a preset. CUSTOM keeps the values as they are.
func apply_preset(new_preset: Preset) -> void:
	preset = new_preset
	match new_preset:
		Preset.LOW:
			_set_values(0.75, AntiAliasing.FXAA, Quality.LOW, 50.0, false, false, false, Quality.LOW, 30.0, 0.5, 50.0, 110.0, 400.0)
		Preset.MEDIUM:
			_set_values(1.0, AntiAliasing.FXAA, Quality.MEDIUM, 80.0, false, false, true, Quality.MEDIUM, 45.0, 0.75, 65.0, 140.0, 700.0)
		Preset.HIGH:
			_set_values(1.0, AntiAliasing.MSAA_2X, Quality.HIGH, 100.0, false, true, true, Quality.HIGH, 60.0, 1.0, 80.0, 160.0, 1300.0)
			indirect_light = true
		Preset.ULTRA:
			_set_values(1.0, AntiAliasing.MSAA_4X, Quality.ULTRA, 150.0, true, true, true, Quality.ULTRA, 90.0, 1.5, 110.0, 220.0, 1300.0)
			indirect_light = true

## Writes every value into a config file section.
func save_to(config: ConfigFile, section: String) -> void:
	for property: Dictionary in _get_values():
		config.set_value(section, property.name, get(property.name))

## Reads what a config file section has. Values it doesn't have stay as they are.
func load_from(config: ConfigFile, section: String) -> void:
	for property: Dictionary in _get_values():
		if config.has_section_key(section, property.name):
			var value: Variant = config.get_value(section, property.name)
			if typeof(value) == property.type or (property.type == TYPE_FLOAT and typeof(value) == TYPE_INT):
				set(property.name, value)

static func preset_from_name(preset_name: String) -> Preset:
	var index := Preset.keys().find(preset_name.to_upper())
	return Preset.values()[index] if index >= 0 else Preset.CUSTOM

func _set_values(scale: float, aa: AntiAliasing, shadows: Quality, shadow_metres: float, ao: bool, fog: bool,
		ssr: bool, clouds: Quality, lights: float, grass: float, grass_metres: float, tree_metres: float, far_tree_metres: float) -> void:
	render_scale = scale
	anti_aliasing = aa
	shadow_quality = shadows
	shadow_distance = shadow_metres
	ambient_occlusion = ao
	indirect_light = false
	volumetric_fog = fog
	reflections = ssr
	glow = true
	cloud_quality = clouds
	light_distance = lights
	grass_density = grass
	grass_distance = grass_metres
	tree_distance = tree_metres
	far_tree_distance = far_tree_metres

func _get_values() -> Array[Dictionary]:
	var values: Array[Dictionary] = []
	for property: Dictionary in get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_STORAGE:
			values.append(property)
	return values
