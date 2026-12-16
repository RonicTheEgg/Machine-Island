shader_type spatial;

// Shallow water near the shore blends into deep water further out.
uniform vec4 shallow_color : source_color = vec4(0.30, 0.85, 0.80, 0.55);
uniform vec4 deep_color : source_color = vec4(0.06, 0.32, 0.58, 0.92);
// How deep the water has to be (in meters) to reach the full deep color.
uniform float depth_fade_distance = 6.0;
uniform vec3 foam_color : source_color = vec3(1.0, 1.0, 1.0);
// How far from the shore the foam reaches, in meters.
uniform float foam_width = 0.9;
uniform float ripple_strength : hint_range(0.0, 0.3) = 0.06;
uniform float wave_speed = 1.0;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Distance between the water surface and whatever is behind it
	// (the sea floor), measured along the view direction.
	// This is the Godot 4.3+ depth formula (reversed Z). On 4.2 or older,
	// use: vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0);
	float depth = texture(depth_texture, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_pos.xyz /= view_pos.w;
	float water_depth = -view_pos.z + VERTEX.z;
	
	// Shallow -> deep color.
	float t = smoothstep(0.0, 1.0, clamp(water_depth / depth_fade_distance, 0.0, 1.0));
	vec4 water_color = mix(shallow_color, deep_color, t);
	
	// Foam along the shoreline, with a wobbling edge.
	float time = TIME * wave_speed;
	float wobble = sin(world_pos.x * 1.7 + time * 1.2) * sin(world_pos.z * 1.9 - time) * 0.5 + 0.5;
	float foam = 1.0 - smoothstep(0.0, foam_width * (0.5 + wobble), water_depth);
	
	ALBEDO = mix(water_color.rgb, foam_color, foam);
	ALPHA = mix(water_color.a, 1.0, foam);
	ROUGHNESS = mix(0.08, 0.9, foam);
	SPECULAR = 0.6;
	
	// Gentle ripples: tilt the surface normal using the slope of a few
	// moving sine waves.
	float dx = 0.6 * cos(world_pos.x * 0.6 + time * 0.9) + 0.35 * cos((world_pos.x + world_pos.z) * 0.35 + time * 0.7);
	float dz = 0.8 * cos(world_pos.z * 0.8 - time * 1.1) + 0.35 * cos((world_pos.x + world_pos.z) * 0.35 + time * 0.7);
	vec3 world_normal = normalize(vec3(-dx * ripple_strength, 1.0, -dz * ripple_strength));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
