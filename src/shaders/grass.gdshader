shader_type spatial;
render_mode cull_disabled;

// Colors are estimated from the mint-green terrain. For an exact match,
// open tip_color's picker and use the eyedropper on your terrain color,
// then make base_color a darker shade of the same green.
uniform vec3 base_color : source_color = vec3(0.14, 0.58, 0.34);
uniform vec3 tip_color : source_color = vec3(0.52, 0.95, 0.52);
// How much each tuft's brightness differs from its neighbours.
uniform float color_variation : hint_range(0.0, 0.3) = 0.12;
uniform float wind_strength : hint_range(0.0, 1.0) = 0.18;
uniform float wind_speed = 1.2;
uniform float wind_scale = 0.12;

varying float tuft_random;

void vertex() {
	// A stable random value (0..1) per tuft, from its world position.
	vec3 origin = MODEL_MATRIX[3].xyz;
	tuft_random = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	
	// UV.y is 0 at the base of the blade and 1 at the tip.
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = TIME * wind_speed + (world_pos.x + world_pos.z) * wind_scale;
	vec3 wind = vec3(sin(phase), 0.0, cos(phase * 0.7)) * wind_strength;
	// Bend more towards the tip, and push in world space so every tuft
	// leans the same way no matter how it was rotated.
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * wind) * UV.y * UV.y;
}

void fragment() {
	vec3 col = mix(base_color, tip_color, UV.y);
	col *= 1.0 + (tuft_random - 0.5) * 2.0 * color_variation;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// Always light the grass as if it faces up, so both sides of a blade
	// are lit the same and it blends with the ground.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
