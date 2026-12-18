shader_type sky;
render_mode use_quarter_res_pass;

// Cloudless day and night panoramas with real volumetric clouds ray-marched over
// them. SkyLightComponent sets the day_night group every frame. The clouds live
// in a curved shell (cloud_base to cloud_top) above the ground and the ray starts at the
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
// Has the moon painted in, so it stays where it is.
uniform sampler2D night_panorama : source_color, filter_linear, hint_default_black;
uniform float night_energy : hint_range(0.0, 8.0) = 1.5;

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
// Tints the skylight on the clouds around sunrise and sunset.
uniform vec3 low_sun_ambient : source_color = vec3(1.0, 0.78, 0.68);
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

group_uniforms night_clouds;
uniform vec3 night_cloud_ambient : source_color = vec3(0.07, 0.10, 0.17);
uniform vec3 night_haze_tint : source_color = vec3(0.07, 0.11, 0.17);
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
// Where the sun is in the panorama image (0..1, left to right, top to bottom).
// Its glow is cut out of there and moved to sun_direction.
uniform vec2 sun_panorama_uv = vec2(0.4995, 0.486);
// How much of the painted glow is left when the sun is high.
uniform float high_glow : hint_range(0.0, 1.0) = 0.3;
uniform float sun_disc_energy : hint_range(0.0, 20.0) = 4.0;
group_uniforms;

// Set at runtime. The defaults are what the editor shows.
group_uniforms day_night;
// 0 is day, 1 is night.
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sun_direction = vec3(0.0, 0.7035, 0.7107);
// The sun or the moon, whichever lights the clouds.
uniform vec3 light_direction = vec3(0.0, 0.7035, 0.7107);
uniform vec3 light_tint : source_color = vec3(1.0);
uniform float light_strength : hint_range(0.0, 2.0) = 1.0;
group_uniforms;

// Where a direction is in a panorama (the same mapping as SKY_COORDS).
vec2 panorama_uv(vec3 dir) {
	return vec2(atan(dir.x, -dir.z) / TAU, acos(clamp(dir.y, -1.0, 1.0)) / PI);
}

// The day panorama has the sun painted at the horizon. Its left edge is the sky
// away from the sun and is used all around. Where the image is brighter than that
// edge is the glow.
vec3 day_sky(vec2 coords, vec3 dir, bool with_disc) {
	vec3 color = texture(sky_panorama, vec2(0.0, coords.y)).rgb;
	vec2 moved = coords - panorama_uv(sun_direction) + sun_panorama_uv;
	moved = vec2(fract(moved.x), clamp(moved.y, 0.001, 0.999));
	vec3 painted = texture(sky_panorama, moved).rgb;
	vec3 extra = painted - texture(sky_panorama, vec2(0.0, moved.y)).rgb;
	float glow = smoothstep(0.0, 0.35, max(extra.r, max(extra.g, extra.b)));
	glow *= mix(1.0, high_glow, smoothstep(0.1, 0.5, sun_direction.y));
	color = mix(color, max(painted, color), glow);
	if (with_disc) {
		color += light_tint * smoothstep(0.99965, 0.9998, dot(dir, sun_direction)) * sun_disc_energy;
	}
	return color * sky_energy;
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
	vec3 sun_light = sun_color * light_tint * sun_intensity * light_strength;

	vec3 ambient_tint = mix(low_sun_ambient, vec3(1.0), smoothstep(0.0, 0.3, sun_direction.y));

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
		vec3 ambient = mix(ambient_bottom, ambient_top, clamp(h, 0.0, 1.0)) * ambient_intensity * ambient_tint;
		ambient = mix(ambient, night_cloud_ambient, night);
		vec3 scattering = (sun_light * beer * phase * powder_term + ambient) * density;
		// Energy-conserving integration over the step.
		float step_transmittance = exp(-density * step_len);
		light += transmittance * scattering * (1.0 - step_transmittance) / max(density, 0.0000001);
		transmittance *= step_transmittance;
	}

	float alpha = 1.0 - transmittance;
	// Aerial perspective: distant clouds fade into the horizon haze.
	float fog = 1.0 - exp(-t_in / haze_distance);
	vec3 haze = mix(haze_tint, night_haze_tint, night) * 0.6 + sky_color * 0.4;
	light = mix(light, haze * alpha, fog);
	float fade = 1.0 - clamp((t_in - max_distance * 0.6) / (max_distance * 0.4), 0.0, 1.0);
	return vec4(light, alpha) * fade;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sun_dir = light_direction;
	vec3 day_color = day_sky(SKY_COORDS, dir, !AT_CUBEMAP_PASS && !AT_QUARTER_RES_PASS);
	vec3 night_color = texture(night_panorama, SKY_COORDS).rgb * night_energy;
	vec3 sky_color = mix(day_color, night_color, night);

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
