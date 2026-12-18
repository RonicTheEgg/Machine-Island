class_name SkyLightComponent extends Node
## Makes the level look like the time of its clock: turns and colours the one
## directional light (the sun, then the moon), and fades the sky, the ambient
## light and the fog. Every peer by itself, visual only, nothing is synced.

# The light fades out within this height above the horizon (1 is straight up).
# The sun and the moon swap while it is off.
const _SUN_FADE_HEIGHT: float = 0.15
const _MOON_FADE_HEIGHT: float = 0.2

@export var clock: DayNightComponent
@export var light: DirectionalLight3D
@export var world_environment: WorldEnvironment

@export_group("Sun")
@export_range(0.0, 4.0, 0.05) var sun_energy: float = 1.0
@export var sun_color: Color = Color(1.0, 1.0, 1.0)
## The sun's colour at the horizon.
@export var low_sun_color: Color = Color(1.0, 0.62, 0.36)
## Height of the sun where it has its full colour (1 is straight up).
@export_range(0.05, 1.0, 0.05) var full_color_height: float = 0.4

@export_group("Moon")
@export_range(0.0, 2.0, 0.01) var moon_energy: float = 0.35
@export var moon_color: Color = Color(0.62, 0.76, 1.0)
## Where the moon is in the night panorama (0 to 1, left to right, top to bottom).
## The moonlight comes from there.
@export var moon_panorama_uv: Vector2 = Vector2(0.5, 0.425)
## How much moonlight the clouds catch, compared to the sun by day.
@export_range(0.0, 1.0, 0.01) var moon_cloud_light: float = 0.12

@export_group("Night")
## Light from everywhere at night. This is what makes the night readable.
@export var night_ambient_color: Color = Color(0.42, 0.58, 1.0)
@export_range(0.0, 2.0, 0.01) var night_ambient_energy: float = 0.16
@export_range(0.0, 1.0, 0.01) var night_fog_energy: float = 0.05

var _moon_direction: Vector3 = Vector3.UP
var _environment: Environment = null
var _sky_material: ShaderMaterial = null

func _ready() -> void:
	if !clock or !light or !world_environment or !world_environment.environment:
		push_error("sky light component is missing a reference")
		set_process(false)
		return
	_environment = world_environment.environment
	if _environment.sky:
		_sky_material = _environment.sky.sky_material as ShaderMaterial
	_moon_direction = _get_panorama_direction(moon_panorama_uv)

func _process(_delta: float) -> void:
	var sun_direction := clock.get_sun_direction()
	var daylight := clock.get_daylight()
	_update_light(sun_direction)
	_update_environment(daylight)
	_update_sky(sun_direction, daylight)

static func find_in(node: Node) -> SkyLightComponent:
	if node == null:
		return null
	for child: Node in node.find_children("*", "", true, false):
		if child is SkyLightComponent:
			return child as SkyLightComponent
	return null

func _update_light(sun_direction: Vector3) -> void:
	var is_sun_up := sun_direction.y > 0.0
	var direction := sun_direction if is_sun_up else _moon_direction
	# The light shines along its -Z.
	light.global_basis = Basis.looking_at(-direction)
	if is_sun_up:
		light.light_color = low_sun_color.lerp(sun_color, smoothstep(0.0, full_color_height, sun_direction.y))
		light.light_energy = sun_energy * smoothstep(0.0, _SUN_FADE_HEIGHT, sun_direction.y)
	else:
		light.light_color = moon_color
		light.light_energy = moon_energy * smoothstep(0.0, _MOON_FADE_HEIGHT, -sun_direction.y)

func _update_environment(daylight: float) -> void:
	# By day the sky gives all the ambient light, like without this component.
	_environment.ambient_light_sky_contribution = daylight
	_environment.ambient_light_color = night_ambient_color
	_environment.ambient_light_energy = night_ambient_energy
	_environment.fog_light_energy = lerpf(night_fog_energy, 1.0, daylight)

func _update_sky(sun_direction: Vector3, daylight: float) -> void:
	if !_sky_material:
		return
	var is_sun_up := sun_direction.y > 0.0
	var strength := light.light_energy / maxf(sun_energy, 0.001)
	if !is_sun_up:
		strength = moon_cloud_light * light.light_energy / maxf(moon_energy, 0.001)
	_sky_material.set_shader_parameter(&"night", 1.0 - daylight)
	_sky_material.set_shader_parameter(&"sun_direction", sun_direction)
	_sky_material.set_shader_parameter(&"light_direction", sun_direction if is_sun_up else _moon_direction)
	_sky_material.set_shader_parameter(&"light_tint", light.light_color)
	_sky_material.set_shader_parameter(&"light_strength", strength)

# The inverse of panorama_uv() in sky_clouds.gdshader.
func _get_panorama_direction(uv: Vector2) -> Vector3:
	var phi := uv.x * TAU
	var theta := uv.y * PI
	return Vector3(sin(theta) * sin(phi), cos(theta), -sin(theta) * cos(phi))
