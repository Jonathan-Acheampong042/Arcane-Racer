shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Red Rock Ridge weathered canyon road shader (iGPU-optimized):
// Samples pre-baked seamless FastNoiseLite detail + normal maps instead of
// per-pixel procedural noise loops.

uniform vec4 asphalt_dark : source_color = vec4(0.11, 0.11, 0.12, 1.0);
uniform vec4 asphalt_worn : source_color = vec4(0.20, 0.18, 0.17, 1.0);
uniform vec4 dust_color : source_color = vec4(0.76, 0.41, 0.20, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.95, 0.68, 0.16, 1.0);
uniform vec4 edge_line_color : source_color = vec4(0.84, 0.88, 0.94, 1.0);
uniform sampler2D detail_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float normal_strength = 0.55;

void fragment() {
	// UV.x = 0.0 (left edge) -> 1.0 (right edge), UV.y = world meters / 12.0 along spline
	float edge_dist = abs(UV.x - 0.5) * 2.0;
	vec2 grit_uv = vec2(UV.x * 3.0, UV.y * 2.0);
	float grit = texture(detail_tex, grit_uv).r;
	float macro = texture(detail_tex, vec2(UV.x * 0.8 + 0.21, UV.y * 0.45)).r;

	// Subtle darker rubber tire grooves at ~0.30 and ~0.70 across road
	float left_track = exp(-pow((UV.x - 0.30) / 0.10, 2.0));
	float right_track = exp(-pow((UV.x - 0.70) / 0.10, 2.0));
	float tire_wear = clamp(left_track + right_track, 0.0, 1.0);

	vec3 road_col = mix(asphalt_worn.rgb, asphalt_dark.rgb, tire_wear * 0.65 + (1.0 - grit) * 0.25);

	// Dashed amber centerline
	float center_mask = 1.0 - smoothstep(0.011, 0.018, abs(UV.x - 0.5));
	float dash = step(0.42, fract(UV.y * 0.95));
	float line_alpha = center_mask * dash * (0.72 + grit * 0.28);
	road_col = mix(road_col, stripe_color.rgb, line_alpha);

	// Crisp faded white outer lane markings
	float outer_line = (1.0 - smoothstep(0.009, 0.016, abs(edge_dist - 0.87)));
	road_col = mix(road_col, edge_line_color.rgb, outer_line * 0.62 * (0.65 + grit * 0.35));

	// Windblown red canyon sand creeping over road shoulders
	float dust_mask = smoothstep(0.68, 0.99, edge_dist + (macro - 0.5) * 0.18);
	road_col = mix(road_col, dust_color.rgb, dust_mask * 0.78);

	ALBEDO = road_col;
	ROUGHNESS = mix(mix(0.76, 0.54, tire_wear), 0.95, dust_mask);
	METALLIC = 0.02;
	NORMAL_MAP = texture(normal_tex, grit_uv * 1.4).rgb;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - tire_wear * 0.35);
}
