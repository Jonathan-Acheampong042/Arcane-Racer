shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 chassis_color : source_color = vec3(0.85, 0.55, 0.16);
uniform vec3 trim_color : source_color = vec3(0.18, 0.86, 0.96);
uniform sampler2D roughness_map : filter_linear_mipmap, repeat_enable;
uniform float chrome_roughness = 0.16;
uniform float dust_roughness = 0.84;
uniform float dust_wear = 0.25;
uniform float rim_strength = 0.35;
uniform float bloom_emission = 1.1;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float wear = clamp(dust_wear + (1.0 - clamp(v_world_normal.y, 0.0, 1.0)) * 0.2, 0.0, 1.0);
	float r_tex = texture(roughness_map, UV * 2.0).r;
	ROUGHNESS = clamp(mix(chrome_roughness, dust_roughness, wear * 0.7 + r_tex * 0.3), 0.1, 0.96);
	METALLIC = mix(0.85, 0.15, wear);
	ALBEDO = mix(chassis_color, chassis_color * 0.65, wear * 0.5);

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - clamp(dot(normalize(v_world_normal), view_dir), 0.0, 1.0), 3.0);
	EMISSION = trim_color * fresnel * rim_strength * bloom_emission;
}
