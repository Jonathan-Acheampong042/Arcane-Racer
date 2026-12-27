shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D reflection_tex : source_color, filter_linear;
uniform vec3 shallow_color : source_color = vec3(0.12, 0.54, 0.56);
uniform vec3 deep_color : source_color = vec3(0.04, 0.18, 0.26);
uniform float caustic_strength = 0.42;
uniform float reflection_mix = 0.55;

float caustic_wave(vec2 uv, float t) {
	vec2 p = uv * 6.0;
	float w1 = sin(p.x * 1.7 + t * 1.9 + cos(p.y * 1.3 - t * 1.4));
	float w2 = cos(p.y * 2.1 - t * 1.6 + sin(p.x * 1.5 + t * 1.2));
	return pow(clamp(0.5 + 0.25 * (w1 + w2), 0.0, 1.0), 3.0);
}

void fragment() {
	vec2 ripple = vec2(sin(UV.x * 24.0 + TIME * 2.2), cos(UV.y * 24.0 - TIME * 1.8)) * 0.015;
	vec2 refl_uv = clamp(SCREEN_UV + ripple, vec2(0.002), vec2(0.998));
	vec3 refl = texture(reflection_tex, refl_uv).rgb;
	float c = caustic_wave(UV, TIME);
	vec3 base_w = mix(deep_color, shallow_color, 0.5);
	ALBEDO = mix(base_w, refl, reflection_mix);
	EMISSION = shallow_color * c * caustic_strength;
	ROUGHNESS = 0.08;
	ALPHA = 0.92;
}
