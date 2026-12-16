shader_type sky;
render_mode use_quarter_res_pass;

// Cloudless panorama with real volumetric clouds ray-marched over it. The clouds
// live in a curved shell 1200-2300 m above the ground and the ray starts at the
// camera's world position, so they have true parallax as the player moves, flat
// bases, billowing tops and self-shadowing.
//
// Visual only: runs on every peer, nothing is synced. Clouds drift from each
// peer's own TIME, so two players will not see exactly the same clouds.
//
// Cost: clouds are marched in the quarter resolution pass and blended into the
// full resolution sky; the radiance cubemap uses a cheaper march without detail.

uniform sampler2D sky_panorama : source_color, filter_linear, hint_default_black;
uniform float sky_energy : hint_range(0.0, 4.0) = 1.0;

group_uniforms shape;
// Large-scale coverage: where clouds cluster and how tall they grow (2D, seamless).
uniform sampler2D weather_map : filter_linear_mipmap, repeat_enable, hint_default_black;
// Billowy base shape (inverted cellular FBM, 3D, seamless).
uniform sampler3D cloud_shape_volume : filter_linear, repeat_enable, hint_default_black;
// Small detail that erodes edges into wisps (simplex FBM, 3D, seamless).
uniform sampler3D cloud_detail_volume : filter_linear, repeat_enable, hint_default_black;
// Cloud layer altitudes in metres.
uniform float cloud_base = 450.0;
uniform float cloud_top = 1100.0;
// Curves the layer down towards the horizon like the real atmosphere.
uniform float planet_radius = 6371000.0;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.55;
// How much the weather map varies coverage from place to place.
uniform float weather_contrast : hint_range(0.0, 3.0) = 1.1;
// Texture repeats per metre.
uniform float weather_scale = 0.00025;
uniform float shape_scale = 0.00105;
uniform float detail_scale = 0.0120;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.5;
// Extinction per metre at full density; higher is thicker, more opaque cloud.
uniform float cloud_density : hint_range(0.0, 0.5) = 0.12;
// Metres per second.
uniform vec3 wind = vec3(10.0, 0.0, 3.5);
group_uniforms;

group_uniforms lighting;
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.82);
uniform float sun_intensity : hint_range(0.0, 10.0) = 3.4;
// Skylight on the underside and top of the layer.
uniform vec3 ambient_bottom : source_color = vec3(0.45, 0.5, 0.64);
uniform vec3 ambient_top : source_color = vec3(0.85, 0.9, 1.0);
uniform float ambient_intensity : hint_range(0.0, 4.0) = 1.25;
// Lower lets more sunlight through thick cloud.
uniform float light_absorption : hint_range(0.0, 2.0) = 0.55;
// Approximates light bouncing around inside the cloud; keeps thick clouds bright.
uniform float multi_scatter : hint_range(0.0, 1.0) = 0.75;
// Darkens the thin edges facing away from the sun (the "powder" look).
uniform float powder : hint_range(0.0, 1.0) = 0.5;
uniform float forward_scatter : hint_range(0.0, 0.95) = 0.55;
uniform float back_scatter : hint_range(-0.95, 0.0) = -0.3;
uniform float back_scatter_weight : hint_range(0.0, 1.0) = 0.25;
// Distant clouds blend into this tint, at this distance in metres.
uniform vec3 haze_tint : source_color = vec3(0.72, 0.73, 0.84);
uniform float haze_distance = 5000.0;
group_uniforms;

group_uniforms quality;
uniform int march_steps : hint_range(8, 128) = 48;
uniform int light_steps : hint_range(1, 8) = 5;
// First step towards the sun in metres; each step after is 1.7x longer.
uniform float light_step = 40.0;
// Steps for the radiance cubemap (reflections and ambient light).
uniform int cubemap_steps : hint_range(4, 64) = 16;
// Clouds further than this (metres) are not drawn.
uniform float max_distance = 45000.0;
// Longest stretch of the layer one ray marches through (low, grazing rays).
uniform float max_march_length = 4000.0;
group_uniforms;

group_uniforms sun;
// Off: light the clouds from the sun painted in the panorama (sunset, matches
// the skybox). On: use the first DirectionalLight3D instead.
uniform bool use_scene_light = false;
// Where the sun is in the panorama image (0..1, left to right, top to bottom).
uniform vec2 sun_panorama_uv = vec2(0.4995, 0.486);
group_uniforms;

// Inverse of Godot's panorama mapping (the one SKY_COORDS uses).
vec3 panorama_dir(vec2 uv) {
	float phi = uv.x * TAU;
	float theta = uv.y * PI;
	return normalize(vec3(sin(theta) * sin(phi), cos(theta), -sin(theta) * cos(phi)));
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float remap01(float value, float low, float high) {
	return clamp((value - low) / max(high - low, 0.0001), 0.0, 1.0);
}

// Henyey-Greenstein phase, scaled so isotropic scattering is 1.
float phase_hg(float mu, float g) {
	float g2 = g * g;
	return (1.0 - g2) / pow(1.0 + g2 - 2.0 * g * mu, 1.5);
}

// Distance along a ray to an altitude above the curved ground. height_above is
// the altitude minus the camera height; curve is (1 - dir.y^2) / (2 * radius).
float shell_distance(float height_above, float dir_y, float curve) {
	float k = max(height_above, 0.0);
	return 2.0 * k / (dir_y + sqrt(dir_y * dir_y + 4.0 * curve * k));
}

// Cloud extinction at a point. h is the height in the layer, 0 at the base and
// 1 at the top. detail_amount 0 skips the detail texture (light rays, far clouds).
float sample_density(vec3 pos, float h, float detail_amount, vec3 wind_offset) {
	if (h <= 0.0 || h >= 1.0) {
		return 0.0;
	}
	float weather = texture(weather_map, (pos.xz + wind_offset.xz) * weather_scale).r;
	float coverage = clamp(cloud_coverage + (weather - 0.5) * weather_contrast, 0.0, 1.0);
	// Cumulus profile: flat base, rounded top, taller where coverage is higher.
	float top = 0.35 + 0.65 * coverage;
	float profile = clamp(h / 0.07, 0.0, 1.0) * (1.0 - clamp((h - top * 0.55) / max(top * 0.45, 0.001), 0.0, 1.0));
	if (profile <= 0.0 || coverage <= 0.0) {
		return 0.0;
	}
	float shape = texture(cloud_shape_volume, (pos + wind_offset) * shape_scale).r;
	float base = remap01(shape * profile, 1.0 - coverage, 1.0);
	if (base <= 0.0) {
		return 0.0;
	}
	if (detail_amount > 0.0) {
		float detail = texture(cloud_detail_volume, (pos + wind_offset * 1.5) * detail_scale).r;
		// Wispy at the base, billowy higher up.
		float upper = clamp(h * 4.0, 0.0, 1.0);
		float erode = mix(detail, 1.0 - detail, upper) * detail_strength * detail_amount;
		base = remap01(base, erode, 1.0);
	}
	return base * cloud_density;
}

// Returns premultiplied cloud colour in rgb and coverage in a.
vec4 march_clouds(vec3 origin, vec3 dir, vec3 sun_dir, vec3 sky_color, int steps, int sun_steps, float detail_on, float jitter, float time) {
	float dir_y = dir.y;
	if (dir_y < -0.02) {
		return vec4(0.0);
	}
	float curve = (1.0 - dir_y * dir_y) / (2.0 * planet_radius);
	float t_in = shell_distance(cloud_base - origin.y, dir_y, curve);
	float t_out = shell_distance(cloud_top - origin.y, dir_y, curve);
	if (t_in > max_distance) {
		return vec4(0.0);
	}
	float step_len = min(t_out - t_in, max_march_length) / float(steps);
	float thickness = cloud_top - cloud_base;
	vec3 wind_offset = wind * time;
	float mu = dot(dir, sun_dir);
	float phase = mix(phase_hg(mu, forward_scatter), phase_hg(mu, back_scatter), back_scatter_weight);
	float detail_amount = detail_on * (1.0 - clamp((t_in - 8000.0) / 20000.0, 0.0, 1.0));
	vec3 sun_light = sun_color * sun_intensity;

	float transmittance = 1.0;
	vec3 light = vec3(0.0);
	for (int i = 0; i < steps; i++) {
		if (transmittance < 0.01) {
			break;
		}
		float t = t_in + (float(i) + jitter) * step_len;
		vec3 pos = origin + dir * t;
		float h = (origin.y + dir_y * t + curve * t * t - cloud_base) / thickness;
		float density = sample_density(pos, h, detail_amount, wind_offset);
		if (density <= 0.00001) {
			continue;
		}
		// March towards the sun to see how much cloud shadows this point.
		float optical = 0.0;
		for (int j = 0; j < sun_steps; j++) {
			float scale = pow(1.7, float(j));
			float d = light_step * (float(j) + 0.5) * scale;
			vec3 light_pos = pos + sun_dir * d;
			float light_h = h + sun_dir.y * d / thickness;
			optical += sample_density(light_pos, light_h, 0.0, wind_offset) * light_step * scale;
		}
		optical *= light_absorption;
		float beer = exp(-optical) + multi_scatter * exp(-optical * 0.25) * 0.5 + multi_scatter * multi_scatter * exp(-optical * 0.06) * 0.25;
		float powder_term = 1.0 - powder * exp(-density * 240.0);
		vec3 ambient = mix(ambient_bottom, ambient_top, clamp(h, 0.0, 1.0)) * ambient_intensity;
		vec3 scattering = (sun_light * beer * phase * powder_term + ambient) * density;
		// Energy-conserving integration over the step.
		float step_transmittance = exp(-density * step_len);
		light += transmittance * scattering * (1.0 - step_transmittance) / max(density, 0.0000001);
		transmittance *= step_transmittance;
	}

	float alpha = 1.0 - transmittance;
	// Aerial perspective: distant clouds fade into the horizon haze.
	float fog = 1.0 - exp(-t_in / haze_distance);
	vec3 haze = haze_tint * 0.6 + sky_color * 0.4;
	light = mix(light, haze * alpha, fog);
	float fade = 1.0 - clamp((t_in - max_distance * 0.6) / (max_distance * 0.4), 0.0, 1.0);
	return vec4(light, alpha) * fade;
}

void sky() {
	vec3 sky_color = texture(sky_panorama, SKY_COORDS).rgb * sky_energy;
	vec3 dir = normalize(EYEDIR);
	vec3 sun_dir = panorama_dir(sun_panorama_uv);
	if (use_scene_light && LIGHT0_ENABLED) {
		sun_dir = LIGHT0_DIRECTION;
	}

	if (AT_CUBEMAP_PASS) {
		// Reflections and ambient light: fewer steps, no detail.
		vec4 clouds = march_clouds(POSITION, dir, sun_dir, sky_color, cubemap_steps, 2, 0.0, 0.5, TIME);
		COLOR = sky_color * (1.0 - clouds.a) + clouds.rgb;
	} else if (AT_QUARTER_RES_PASS) {
		vec4 clouds = march_clouds(POSITION, dir, sun_dir, sky_color, march_steps, light_steps, 1.0, hash13(dir * 4096.0), TIME);
		COLOR = clouds.rgb;
		ALPHA = clouds.a;
	} else {
		COLOR = sky_color * (1.0 - QUARTER_RES_COLOR.a) + QUARTER_RES_COLOR.rgb;
	}
}
