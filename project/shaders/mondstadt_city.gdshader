shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Forward+ Stylized Teyvat Architecture Shader for Official Mondstadt City Mesh.
// Enhances the official 1024x1024 Mondstadt diffuse atlas with crisp world-space
// triplanar stone/plaster/cobblestone micro-detail normals, ORM roughness variation,
// luminance-preserving micro-sharpening, and subtle Genshin-style sunlit ambiance.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wall_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float wall_uv_scale = 0.24;
uniform float floor_uv_scale = 0.22;
uniform float micro_normal_strength = 0.42;
uniform float sharpen_strength = 0.28;
uniform float albedo_gain = 1.08;
uniform float saturation_boost = 1.12;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

vec3 unpack_normal_xy(vec3 raw, float strength) {
	vec3 n = raw * 2.0 - 1.0;
	n.xy *= strength;
	return normalize(n);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 texel = 1.0 / vec2(textureSize(albedo_tex, 0));
	vec3 base = texture(albedo_tex, UV).rgb;

	// Subtle luminance-preserving unsharp contrast lift so official 1K atlas details stay crisp up close
	vec3 n_avg = (
		texture(albedo_tex, clamp(UV + vec2(texel.x, 0.0), vec2(0.001), vec2(0.999))).rgb +
		texture(albedo_tex, clamp(UV - vec2(texel.x, 0.0), vec2(0.001), vec2(0.999))).rgb +
		texture(albedo_tex, clamp(UV + vec2(0.0, texel.y), vec2(0.001), vec2(0.999))).rgb +
		texture(albedo_tex, clamp(UV - vec2(0.0, texel.y), vec2(0.001), vec2(0.999))).rgb
	) * 0.25;
	vec3 sharp = clamp(base + (base - n_avg) * sharpen_strength, vec3(0.0), vec3(1.0));

	// Gentle Genshin Teyvat daylight vibrancy boost (avoid muddy grey shadows)
	float lum = dot(sharp, vec3(0.2126, 0.7152, 0.0722));
	vec3 vibrant = mix(vec3(lum), sharp, saturation_boost) * albedo_gain;

	// World-space triplanar weights for seamless micro-surface grain (stone/plaster/cobblestone)
	vec3 wn = abs(normalize(v_world_norm));
	float is_floor = smoothstep(0.62, 0.84, wn.y);
	float is_roof = smoothstep(0.18, 0.56, wn.y) * (1.0 - is_floor) * smoothstep(0.10, 0.24, max(sharp.r - sharp.g, sharp.g - sharp.r));

	vec2 uv_xz = v_world_pos.xz * floor_uv_scale;
	vec2 uv_xy = v_world_pos.xy * wall_uv_scale;
	vec2 uv_zy = v_world_pos.zy * wall_uv_scale;
	float wall_blend = smoothstep(0.35, 0.65, wn.x / max(wn.x + wn.z, 0.0001));
	vec2 uv_wall = mix(uv_xy, uv_zy, wall_blend);

	vec3 floor_arm = texture(floor_arm_tex, uv_xz).rgb;
	vec3 wall_arm = texture(wall_arm_tex, uv_wall).rgb;
	vec3 arm = mix(wall_arm, floor_arm, is_floor);

	vec3 floor_n = texture(floor_normal_tex, uv_xz).rgb;
	vec3 wall_n = texture(wall_normal_tex, uv_wall).rgb;
	vec3 detail_n = mix(wall_n, floor_n, is_floor);

	// Distance-attenuated micro-detail so distant skyline stays painterly and alias-free
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float detail_fade = 1.0 - smoothstep(28.0, 95.0, cam_dist);

	// Subtle warm-stone micro-modulation from ARM AO channel
	float micro_grain = mix(1.0, 0.88 + 0.22 * arm.r, 0.55 * detail_fade);
	float vertex_ao = clamp(COLOR.r, 0.72, 1.0);

	// Soft cool-blue shadow bounce in lower crevices, warm sunlit sheen on upper roofs
	vec3 teyvat_tint = mix(vec3(0.95, 0.97, 1.02), vec3(1.02, 1.00, 0.96), smoothstep(0.0, 32.0, v_world_pos.y));

	ALBEDO = clamp(vibrant * micro_grain * teyvat_tint, vec3(0.0), vec3(1.0));
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), detail_n, micro_normal_strength * detail_fade);
	NORMAL_MAP_DEPTH = 0.85;
	ROUGHNESS = clamp(mix(mix(0.86, 0.78, is_floor), 0.66, is_roof) * mix(0.88, 1.10, arm.g), 0.42, 0.96);
	METALLIC = 0.02;
	SPECULAR = mix(0.36, 0.48, is_roof);
	AO = clamp(vertex_ao * mix(1.0, arm.r, 0.35 * detail_fade), 0.55, 1.0);
	AO_LIGHT_AFFECT = 0.42;
}
