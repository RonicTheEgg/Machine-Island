shader_type spatial;

uniform float height = 64.0;
uniform sampler2D color_gradient : repeat_disable;
uniform sampler2D normal_map : repeat_enable;

// Bare rock on slopes that are too steep for grass, and on the peaks.
uniform vec3 rock_color : source_color = vec3(0.46, 0.45, 0.43);
// Flatness (1 is flat) where the rock starts and where it covers everything.
uniform float rock_flatness_start : hint_range(0.0, 1.0) = 0.82;
uniform float rock_flatness_full : hint_range(0.0, 1.0) = 0.68;
// Heights in meters where the peaks start to turn into rock and are all rock.
uniform float rock_height_start = 32.0;
uniform float rock_height_full = 50.0;

varying vec3 model_vertex;
varying float flatness;

void vertex() {
	model_vertex = VERTEX;
	flatness = NORMAL.y;
}

void fragment() {
	float gradient_uv = (model_vertex.y / height) + 0.5;
	vec3 ground = texture(color_gradient, vec2(gradient_uv)).rgb;
	float steep = 1.0 - smoothstep(rock_flatness_full, rock_flatness_start, flatness);
	float high = smoothstep(rock_height_start, rock_height_full, model_vertex.y);
	ALBEDO = mix(ground, rock_color, max(steep, high));
	NORMAL_MAP = texture(normal_map, UV).xyz;
}
