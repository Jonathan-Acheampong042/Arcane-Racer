shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Sunspire Canyon terrain shader (iGPU-optimized):
// Samples pre-baked seamless FastNoiseLite detail + normal maps instead of
// running ~188 procedural hash evaluations per pixel every frame.

uniform vec4 sand_light : source_color = vec4(0.86, 0.50, 0.26, 1.0);
uniform vec4 sand_dark : source_color = vec4(0.45, 0.20, 0.10, 1.0);
uniform vec4 rock_strata : source_color = vec4(0.30, 0.13, 0.08, 1.0);
uniform sampler2D detail_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float uv_scale = 0.045;
uniform float strata_freq = 1.05;
uniform float normal_strength = 0.85;
uniform float roughness_sand = 0.93;
uniform float roughness_vein = 0.52;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv_macro = v_world_pos.xz * uv_scale;
	vec2 uv_micro = v_world_pos.xz * (uv_scale * 3.1) + vec2(0.37, 0.19);
	float slope = 1.0 - clamp(v_world_nrm.y, 0.0, 1.0);

	float n_macro = texture(detail_tex, uv_macro).r;
	float n_micro = texture(detail_tex, uv_micro).r;
	float detail = mix(n_macro, n_micro, 0.38);

	// Layered canyon strata bands
	float strata_band = sin(v_world_pos.y * strata_freq + n_macro * 4.2) * 0.5 + 0.5;
	vec3 base_sand = mix(sand_dark.rgb, sand_light.rgb, clamp(detail * 1.15, 0.0, 1.0));
	vec3 cliff = mix(rock_strata.rgb, sand_dark.rgb, strata_band);
	vec3 albedo = mix(base_sand, cliff, smoothstep(0.18, 0.62, slope));

	// Crevice AO darkening
	float ao = clamp(0.55 + detail * 0.60, 0.35, 1.0);
	albedo *= mix(0.78, 1.0, ao);

	// Roughness split between matte windblown sand and smoother rock veins
	float vein = smoothstep(0.62, 0.85, n_macro);
	ROUGHNESS = mix(roughness_sand, roughness_vein, vein * (0.35 + slope * 0.65));
	METALLIC = vein * 0.08;
	AO = ao;
	ALBEDO = albedo;

	// Normal detail from pre-baked seamless normal map
	vec3 n_map = texture(normal_tex, uv_micro).rgb;
	NORMAL_MAP = n_map;
	NORMAL_MAP_DEPTH = normal_strength * (0.75 + slope * 0.75);
}
