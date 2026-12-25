shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A rounded box with a tail at the bottom, always facing the camera. The quad is
// "size" metres big, tail included.
uniform vec4 fill_color : source_color = vec4(1.0);
uniform vec4 border_color : source_color = vec4(0.1, 0.12, 0.15, 1.0);
instance uniform vec2 size = vec2(1.0, 0.5);
uniform float corner = 0.08;
uniform float border = 0.014;
uniform float tail = 0.1;
instance uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float box_distance(vec2 at, vec2 extent) {
	vec2 outside = abs(at) - extent + corner;
	return length(max(outside, 0.0)) + min(max(outside.x, outside.y), 0.0) - corner;
}

void fragment() {
	// Metres from the bottom middle, up is positive.
	vec2 at = vec2((UV.x - 0.5) * size.x, (1.0 - UV.y) * size.y);
	vec2 extent = vec2(size.x, size.y - tail) * 0.5;
	float box = box_distance(at - vec2(0.0, tail + extent.y), extent);
	// A triangle with its tip at the bottom, reaching into the box.
	float slope = 0.7;
	float wedge = max((abs(at.x) - at.y * slope) / sqrt(1.0 + slope * slope), at.y - tail - border * 2.0);
	float edge = min(box, wedge);
	float blur = max(fwidth(edge), 0.0001);
	float inside = 1.0 - smoothstep(-border - blur, -border, edge);
	ALBEDO = mix(border_color.rgb, fill_color.rgb, inside);
	ALPHA = (1.0 - smoothstep(-blur, 0.0, edge)) * mix(border_color.a, fill_color.a, inside) * opacity;
}
