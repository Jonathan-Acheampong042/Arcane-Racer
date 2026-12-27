shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Canyon racing banner with wind flutter + backlit subsurface scattering (SSS).

uniform vec4 fabric_color : source_color = vec4(0.86, 0.25, 0.09, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.0, 0.88, 1.0, 1.0);
uniform vec4 backlight_color : source_color = vec4(1.0, 0.56, 0.18, 1.0);
uniform float wind_speed = 2.6;
uniform float wind_amp = 0.26;
uniform float sss_strength = 1.15;

void vertex() {
	// UV.x == 0 stays pinned to pole; UV.x == 1 flutters freely in desert wind
	float flex = UV.x * UV.x;
	float wave = sin(TIME * wind_speed + UV.x * 5.2 + UV.y * 2.4) * wind_amp;
	VERTEX.z += wave * flex;
	VERTEX.y += cos(TIME * wind_speed * 0.7 + UV.x * 3.8) * (wind_amp * 0.25) * flex;
}

void fragment() {
	float stripe = smoothstep(0.42, 0.44, UV.y) * (1.0 - smoothstep(0.56, 0.58, UV.y));
	float tip = smoothstep(0.82, 0.84, UV.x);
	vec3 col = mix(fabric_color.rgb, stripe_color.rgb, max(stripe, tip * 0.5));
	ALBEDO = col;
	ROUGHNESS = 0.86;
	BACKLIGHT = mix(backlight_color.rgb, stripe_color.rgb * 0.7, stripe) * sss_strength;
}
