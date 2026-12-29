shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Stylized Teyvat Breeze Foliage & Banner Shader for HD Mondstadt City:
// Double-sided alpha-scissor pine boughs, flowerbeds, climbing ivy, grass tufts & hanging banners
// with layered Anemo wind sway, proper backface normal flip & sunlit leaf translucency.

global uniform vec3 main_light_direction;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_alpha_scissor = true;
uniform float alpha_cutoff = 0.42;
uniform float wind_strength = 0.065;
uniform float wind_speed = 1.65;
uniform float translucency = 0.28;
uniform float saturation_boost = 1.16;
uniform float albedo_gain = 1.12;

varying vec3 v_world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Layered gentle Mondstadt breeze wave anchored cleanly by world position
	float t = TIME * wind_speed;
	float gust = sin(wp.x * 0.24 + wp.z * 0.19 + t) * 0.65 + cos(wp.x * 0.53 - wp.z * 0.41 + t * 1.45) * 0.35;
	float flutter = sin(wp.y * 2.1 + wp.x * 1.7 + t * 2.6) * 0.28;
	vec3 sway = vec3(gust * 0.78 + flutter * 0.22, flutter * 0.15, gust * 0.62 - flutter * 0.18) * wind_strength;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(sway, 0.0)).xyz;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (use_alpha_scissor) {
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
	}

	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}

	vec3 col = tex.rgb;
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = clamp(mix(vec3(lum), col, saturation_boost) * albedo_gain, vec3(0.0), vec3(1.0));

	// Warm sunlit backlit leaf translucency (signature Genshin Impact vibrant greens & petals)
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 sun_dir = normalize(main_light_direction);
	float backlit = pow(clamp(dot(-view_dir, sun_dir), 0.0, 1.0), 2.6);
	vec3 sss = col * vec3(1.18, 1.12, 0.78) * (0.06 + backlit * translucency);

	ALBEDO = col;
	ROUGHNESS = 0.74;
	METALLIC = 0.0;
	SPECULAR = 0.28;
	EMISSION = sss;
}
