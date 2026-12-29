shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_always, diffuse_burley, specular_schlick_ggx;

// Shimmering Teyvat Plaza Fountain, Canal & Barbatos Reflecting Pool Water Shader.
// Animated multi-frequency ripples, crystal cerulean-turquoise depth tint, sky Fresnel & sun sparkles.

global uniform vec3 main_light_direction;

uniform vec3 water_tint : source_color = vec3(0.18, 0.74, 0.88);
uniform vec3 deep_tint : source_color = vec3(0.08, 0.44, 0.68);
uniform vec3 sky_reflect : source_color = vec3(0.68, 0.90, 1.00);
uniform float water_alpha = 0.82;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float ripple_h(vec2 p, float t) {
	float w1 = vnoise(p * 1.45 + vec2(t * 0.85, -t * 0.55));
	float w2 = vnoise(p * 2.85 + vec2(-t * 0.70, t * 0.95));
	float w3 = sin(length(p) * 3.2 - t * 3.4) * 0.18;
	return w1 * 0.52 + w2 * 0.34 + w3;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(v_world_pos.x * 2.4 + TIME * 2.6) * cos(v_world_pos.z * 2.4 + TIME * 2.2) * 0.014;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float t = TIME;
	float eps = 0.10;
	float h0 = ripple_h(wp, t);
	float hx = ripple_h(wp + vec2(eps, 0.0), t);
	float hz = ripple_h(wp + vec2(0.0, eps), t);
	vec3 wn = normalize(vec3((h0 - hx) * 0.65, 1.0, (h0 - hz) * 0.65));

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fres = pow(clamp(1.0 - max(dot(wn, view_dir), 0.0), 0.0, 1.0), 2.8);
	float caustic = smoothstep(0.56, 0.86, h0);

	vec3 col = mix(deep_tint, water_tint, 0.55 + 0.45 * caustic);
	col = mix(col, sky_reflect, clamp(fres * 0.78, 0.0, 0.88));
	col += vec3(0.18, 0.28, 0.30) * caustic * 0.45;

	vec3 sun_dir = normalize(main_light_direction);
	vec3 hv = normalize(sun_dir + view_dir);
	float sparkle = pow(max(dot(wn, hv), 0.0), 110.0);

	ALBEDO = col;
	ALPHA = clamp(water_alpha + fres * 0.16, 0.72, 0.96);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = 0.07;
	METALLIC = 0.06;
	SPECULAR = 0.88;
	EMISSION = vec3(1.0, 0.97, 0.90) * sparkle * 1.15;
}
