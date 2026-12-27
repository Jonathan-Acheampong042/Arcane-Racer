shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Hero vehicle paint shader:
// 1. Roughness map splitting chrome/clearcoat paint from matte rust & wear patches
// 2. Crisp Fresnel rim light in emissive arcane hue

uniform vec4 paint_color : source_color = vec4(0.06, 0.11, 0.18, 1.0);
uniform vec4 wear_color : source_color = vec4(0.42, 0.18, 0.09, 1.0);
uniform vec4 rim_color : source_color = vec4(0.0, 0.90, 1.0, 1.0);
uniform float metallic_base : hint_range(0.0, 1.0) = 0.88;
uniform float roughness_paint : hint_range(0.04, 1.0) = 0.16;
uniform float roughness_rust : hint_range(0.3, 1.0) = 0.86;
uniform float wear_amount : hint_range(0.0, 1.0) = 0.18;
uniform float rim_power : hint_range(1.0, 6.0) = 3.2;
uniform float rim_strength : hint_range(0.0, 3.0) = 1.25;

varying vec3 v_local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float grit = noise3(v_local_pos * 3.8) * 0.65 + noise3(v_local_pos * 10.5) * 0.35;
	float rust_edge = smoothstep(1.0 - wear_amount - 0.14, 1.0 - wear_amount + 0.06, grit);
	// Bias wear slightly toward lower rocker panels
	float lower_bias = smoothstep(0.55, -0.15, v_local_pos.y);
	float wear_mask = clamp(rust_edge * (0.45 + lower_bias * 0.75), 0.0, 1.0) * step(0.01, wear_amount);

	ALBEDO = mix(paint_color.rgb, wear_color.rgb, wear_mask);
	METALLIC = mix(metallic_base, 0.08, wear_mask);
	ROUGHNESS = mix(roughness_paint, roughness_rust, wear_mask);
	CLEARCOAT = mix(0.75, 0.0, wear_mask);
	CLEARCOAT_ROUGHNESS = 0.08;

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, rim_power);
	EMISSION = rim_color.rgb * fresnel * rim_strength * (1.0 - wear_mask * 0.6);
}
