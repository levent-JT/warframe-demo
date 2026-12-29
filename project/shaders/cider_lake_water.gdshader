shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Stylized Teyvat Cider Lake Water Shader (Genshin Impact Mondstadt Lagoon).
// Opaque Forward+ water with animated dual-scrolling wave ripples, Fresnel sky bounce,
// sunlit glitter sparkles, and turquoise-to-cerulean depth gradient around Mondstadt Island.

global uniform vec3 main_light_direction;

uniform vec3 shallow_color : source_color = vec3(0.18, 0.68, 0.78);
uniform vec3 deep_color : source_color = vec3(0.07, 0.32, 0.56);
uniform vec3 sky_reflect_color : source_color = vec3(0.58, 0.84, 1.00);
uniform vec3 foam_color : source_color = vec3(0.92, 0.98, 1.00);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float wave_height(vec2 p, float t) {
	float w1 = vnoise(p * 0.14 + vec2(t * 0.22, t * 0.14));
	float w2 = vnoise(p * 0.31 + vec2(-t * 0.18, t * 0.26));
	float w3 = vnoise(p * 0.68 + vec2(t * 0.35, -t * 0.29));
	return w1 * 0.52 + w2 * 0.32 + w3 * 0.16;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ripple = sin(v_world_pos.x * 0.11 + TIME * 1.1) * cos(v_world_pos.z * 0.09 + TIME * 0.85);
	VERTEX.y += ripple * 0.05;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float t = TIME;

	// Analytical finite-difference ripple normal
	float eps = 0.45;
	float h0 = wave_height(wp, t);
	float hx = wave_height(wp + vec2(eps, 0.0), t);
	float hz = wave_height(wp + vec2(0.0, eps), t);
	vec3 wave_n = normalize(vec3((h0 - hx) * 0.55, 1.0, (h0 - hz) * 0.55));

	// Elliptical distance from HD Mondstadt Island footprint (X:-72..60, Z:-136..116) for turquoise shallows & shore foam
	vec2 island_rel = (wp - vec2(-6.0, -10.0)) / vec2(76.0, 130.0);
	float island_r = length(island_rel);
	float shallow_t = 1.0 - smoothstep(0.88, 1.55, island_r);
	float far_t = smoothstep(2.2, 5.2, island_r);

	// Soft frothy shore ripple right near island stone base
	float shore_band = (1.0 - smoothstep(0.88, 1.08, island_r)) * smoothstep(0.65, 0.92, island_r);
	float foam = shore_band * smoothstep(0.46, 0.72, h0 + 0.12 * sin(island_r * 38.0 - t * 2.2));

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(clamp(1.0 - max(dot(wave_n, view_dir), 0.0), 0.0, 1.0), 3.2);

	vec3 water_col = mix(deep_color, shallow_color, shallow_t);
	water_col = mix(water_col, sky_reflect_color, clamp(fresnel * 0.72 + far_t * 0.25, 0.0, 0.85));
	water_col = mix(water_col, foam_color, foam * 0.65);

	// Sun sparkle glints aligned with the arena's main Teyvat sun
	vec3 sun_dir = normalize(main_light_direction);
	vec3 half_v = normalize(sun_dir + view_dir);
	float sparkle = pow(max(dot(wave_n, half_v), 0.0), 96.0) * (1.0 - far_t * 0.7);

	ALBEDO = water_col;
	NORMAL = normalize((VIEW_MATRIX * vec4(wave_n, 0.0)).xyz);
	ROUGHNESS = mix(0.11, 0.26, foam);
	METALLIC = 0.08;
	SPECULAR = 0.78;
	EMISSION = vec3(1.0, 0.96, 0.86) * sparkle * 0.85;
}
