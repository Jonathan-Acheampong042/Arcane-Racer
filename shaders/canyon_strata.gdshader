shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sand_color : source_color = vec3(0.76, 0.43, 0.22);
uniform vec3 strata_color : source_color = vec3(0.45, 0.19, 0.11);
uniform vec3 rim_color : source_color = vec3(1.0, 0.68, 0.32);
uniform float uv_scale = 0.04;
uniform float strata_freq = 0.35;
uniform float ao_strength = 0.45;
uniform float rim_power = 3.2;
uniform float rim_strength = 0.22;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = v_world_pos.xz * uv_scale;
	float n = noise2(uv * 3.0) * 0.65 + noise2(uv * 9.0) * 0.35;
	float bands = 0.5 + 0.5 * sin(v_world_pos.y * strata_freq + n * 3.5);
	vec3 tex_albedo = texture(albedo_tex, uv).rgb;
	vec3 base_col = mix(sand_color, strata_color, bands * 0.65) * mix(vec3(1.0), tex_albedo, 0.55);

	float crevice = clamp(1.0 - smoothstep(-1.5, 6.0, v_world_pos.y) * 0.45 + (n - 0.5) * 0.35, 0.0, 1.0);
	ALBEDO = base_col * mix(1.0, crevice, ao_strength);

	vec3 n_map = texture(normal_tex, uv).xyz * 2.0 - 1.0;
	NORMAL_MAP = normalize(mix(vec3(0.0, 0.0, 1.0), n_map, 0.65));

	float rough_sample = texture(roughness_tex, uv).r;
	ROUGHNESS = clamp(mix(0.82, rough_sample, 0.55), 0.55, 0.98);
	METALLIC = 0.02;

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - clamp(dot(normalize(v_world_normal), view_dir), 0.0, 1.0), rim_power);
	EMISSION = rim_color * fresnel * rim_strength;
}
