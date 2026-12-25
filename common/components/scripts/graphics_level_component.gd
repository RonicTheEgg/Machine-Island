class_name GraphicsLevelComponent extends Node
## Applies the player's graphics settings (Settings.graphics) to its level: the
## screen effects, the sun's shadows, the clouds, grass and trees. Again whenever
## they change. Every peer by itself, visual only.

@export var world_environment: WorldEnvironment
@export var light: DirectionalLight3D
## Optional. Without it there is no grass or trees to set.
@export var terrain: Terrain
## Optional. Draws the trees in the distance.
@export var far_trees: FarTreesComponent

# The level's own grass density, which the setting multiplies.
var _grass_density: float = 1.0

func _ready() -> void:
	if !world_environment or !world_environment.environment or !light:
		push_error("graphics level component is missing a reference")
		return
	if terrain:
		_grass_density = terrain.grass_density
	Settings.graphics_changed.connect(apply)
	apply()

static func find_in(node: Node) -> GraphicsLevelComponent:
	return ComponentFinder.find(node, GraphicsLevelComponent) as GraphicsLevelComponent

func apply() -> void:
	var graphics := Settings.graphics
	var environment := world_environment.environment
	environment.ssao_enabled = graphics.ambient_occlusion
	environment.ssil_enabled = graphics.indirect_light
	environment.ssr_enabled = graphics.reflections
	environment.glow_enabled = graphics.glow
	environment.volumetric_fog_enabled = graphics.volumetric_fog
	light.shadow_enabled = graphics.shadow_quality != GraphicsSettings.Quality.OFF
	var is_detailed := graphics.shadow_quality >= GraphicsSettings.Quality.HIGH
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if is_detailed else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_max_distance = graphics.shadow_distance
	_apply_clouds(environment.sky, graphics.cloud_quality)
	if terrain:
		_apply_terrain(graphics)
	if far_trees:
		far_trees.view_distance = graphics.far_tree_distance

func _apply_clouds(sky: Sky, quality: GraphicsSettings.Quality) -> void:
	if !sky:
		return
	var level := maxi(quality, GraphicsSettings.Quality.LOW) - 1
	var radiance: Array[Sky.RadianceSize] = [Sky.RADIANCE_SIZE_64, Sky.RADIANCE_SIZE_128, Sky.RADIANCE_SIZE_256, Sky.RADIANCE_SIZE_256]
	sky.radiance_size = radiance[level]
	var material := sky.sky_material as ShaderMaterial
	if material:
		material.set_shader_parameter(&"march_steps", [24, 36, 48, 64][level])
		material.set_shader_parameter(&"light_steps", [3, 4, 5, 6][level])
		material.set_shader_parameter(&"cubemap_steps", [8, 12, 16, 16][level])

# The terrain rebuilds its chunks when one of these changes, so only on a change.
func _apply_terrain(graphics: GraphicsSettings) -> void:
	var density := _grass_density * graphics.grass_density
	if !is_equal_approx(terrain.grass_density, density):
		terrain.grass_density = density
	if !is_equal_approx(terrain.grass_view_distance, graphics.grass_distance):
		terrain.grass_view_distance = graphics.grass_distance
	if !is_equal_approx(terrain.tree_view_distance, graphics.tree_distance):
		terrain.tree_view_distance = graphics.tree_distance
