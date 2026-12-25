shader_type spatial;

// One flat color, and the same wind as the trees (see the shader in tree.tscn).
// How much a plant bends is set per model, on its MeshInstance3D.
uniform vec4 albedo : source_color = vec4(1.0);
uniform float sway_speed : hint_range(0.0, 5.0) = 1.0;
uniform vec2 wind_direction = vec2(1.0, 0.3);
// Metres the top moves. 0 stands still.
instance uniform float sway_strength : hint_range(0.0, 2.0) = 0.0;
// Height of the plant in metres, as it stands in the world.
instance uniform float plant_height : hint_range(0.1, 20.0) = 2.0;

void vertex() {
	// Each plant gets its own phase from its position, so they don't move in sync.
	vec3 origin = MODEL_MATRIX[3].xyz;
	float t = TIME * sway_speed + origin.x * 0.35 + origin.z * 0.25;
	float sway = sin(t) + 0.4 * sin(t * 2.3 + 1.7);

	// 0 at the ground, 1 at the top. Squared so the base stays stiff. In world
	// space, because the models are turned and scaled when they are imported.
	float height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - origin.y;
	float bend = clamp(height / plant_height, 0.0, 1.2);
	vec3 offset = vec3(wind_direction.x, 0.0, wind_direction.y) * sway * sway_strength * bend * bend;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * offset;
}

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
}
