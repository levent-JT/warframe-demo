shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Gen-3 Stylized Teyvat Architectural Forward+ Shader for High-Definition Mondstadt City.
// Preserves hand-painted miHoYo 1K/2K brushwork while enriching every surface class
// (stone walls, cobblestone plazas, terracotta/slate roofs, Cathedral/Barbatos marble,
// timber woodwork, leaded glass windows, wrought-iron lamps & windmill sails) with
// subtle triplanar micro-relief, luminous Teyvat sky-bounce tinting & realistic specularity.

global uniform vec3 main_light_direction;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D custom_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

// 0=Stone/Plaster, 1=Cobblestone Ground, 2=Roof Shingles, 3=Cathedral/Marble Statue,
// 4=Wood/Props, 5=Windows/Doors, 6=Lamps/Lanterns, 7=Windmills
uniform int surface_kind = 0;
uniform bool use_custom_normal = false;
uniform bool use_alpha_scissor = false;
uniform float alpha_cutoff = 0.45;
uniform float uv_micro_scale = 0.34;
uniform float micro_normal_strength = 0.28;
uniform float sharpen_strength = 0.16;
uniform float albedo_gain = 1.07;
uniform float saturation_boost = 1.12;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (use_alpha_scissor) {
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
	}

	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float detail_fade = 1.0 - smoothstep(26.0, 96.0, cam_dist);

	// Distance-attenuated luminance-preserving micro-sharpening so hand-painted stone & wood stay razor sharp
	vec3 base = tex.rgb;
	if (sharpen_strength > 0.001 && detail_fade > 0.02) {
		vec2 texel = 1.0 / vec2(textureSize(albedo_tex, 0));
		vec3 n_avg = (
			texture(albedo_tex, UV + vec2(texel.x, 0.0)).rgb +
			texture(albedo_tex, UV - vec2(texel.x, 0.0)).rgb +
			texture(albedo_tex, UV + vec2(0.0, texel.y)).rgb +
			texture(albedo_tex, UV - vec2(0.0, texel.y)).rgb
		) * 0.25;
		base = clamp(base + (base - n_avg) * (sharpen_strength * detail_fade), vec3(0.0), vec3(1.0));
	}

	// Clean sunlit Teyvat palette lift (vivid roofs, warm limestone, luminous cerulean shadows)
	float lum = dot(base, vec3(0.2126, 0.7152, 0.0722));
	vec3 vibrant = mix(vec3(lum), base, saturation_boost) * albedo_gain;

	// World-space triplanar micro-grain (subtle so official brushwork remains dominant)
	vec3 wn = abs(normalize(v_world_norm));
	float is_up = smoothstep(0.58, 0.85, wn.y);
	vec2 uv_wall = mix(v_world_pos.xy, v_world_pos.zy, smoothstep(0.35, 0.65, wn.x / max(wn.x + wn.z, 0.0001))) * uv_micro_scale;
	vec2 uv_micro = mix(uv_wall, v_world_pos.xz * uv_micro_scale, is_up);

	vec3 arm = texture(detail_arm_tex, uv_micro).rgb;
	vec3 micro_n = texture(detail_normal_tex, uv_micro).rgb;

	float rough = 0.84;
	float metal = 0.02;
	float spec = 0.40;
	vec3 emit = vec3(0.0);
	float n_str = micro_normal_strength * detail_fade;

	if (surface_kind == 1) {
		// Cobblestone plazas & streets: subtle sunlit flagstone sheen
		rough = mix(0.68, 0.84, arm.g);
		spec = 0.48;
		n_str *= 1.15;
	} else if (surface_kind == 2) {
		// Terracotta & teal-slate roof tiles: richer specular ridge sheen
		rough = mix(0.48, 0.66, arm.g);
		spec = 0.56;
		n_str *= 0.65;
	} else if (surface_kind == 3) {
		// Cathedral carved stonework & Barbatos Anemo Archon statue: luminous ivory/marble bounce
		rough = mix(0.56, 0.72, arm.g);
		spec = 0.54;
		vibrant *= vec3(1.03, 1.03, 1.02);
		n_str *= 0.75;
	} else if (surface_kind == 4) {
		// Timber pillars, barrels, stalls, signage
		rough = mix(0.72, 0.88, arm.g);
		spec = 0.36;
		n_str *= 0.55;
	} else if (surface_kind == 5) {
		// Windows & carved doors: detect bright/cool glass panes for Fresnel sky reflection & warm interior gleam
		float maxc = max(base.r, max(base.g, base.b));
		float minc = min(base.r, min(base.g, base.b));
		float sat = (maxc - minc) / max(maxc, 0.001);
		float is_glass = smoothstep(0.42, 0.68, lum) * (1.0 - smoothstep(0.18, 0.42, sat));
		float is_warm_glass = smoothstep(0.48, 0.72, base.r) * smoothstep(0.36, 0.62, base.g) * (1.0 - smoothstep(0.48, 0.78, base.b));
		float glass_mask = clamp(max(is_glass, is_warm_glass * 0.7), 0.0, 1.0);
		rough = mix(0.78, 0.16, glass_mask);
		spec = mix(0.38, 0.88, glass_mask);
		metal = mix(0.02, 0.18, glass_mask);
		emit = mix(vec3(0.14, 0.22, 0.32), vec3(0.42, 0.32, 0.16), is_warm_glass) * glass_mask * 0.28;
		n_str *= (1.0 - glass_mask * 0.85) * 0.50;
	} else if (surface_kind == 6) {
		// Mondstadt wrought-iron street lamps & Alchemy bench: gentle golden lantern glow
		float is_lantern = smoothstep(0.62, 0.86, lum);
		rough = mix(0.42, 0.18, is_lantern);
		metal = mix(0.48, 0.0, is_lantern);
		spec = 0.68;
		emit = vec3(1.0, 0.84, 0.52) * is_lantern * 0.95;
		n_str *= 0.35;
	} else if (surface_kind == 7) {
		// Giant & turret windmill sails: bright canvas + forged iron hubs
		rough = mix(0.66, 0.80, arm.g);
		spec = 0.44;
		vibrant *= vec3(1.04, 1.03, 1.00);
		n_str *= 0.45;
	} else {
		// Default stone walls, plaster facades, arches
		rough = mix(0.76, 0.90, arm.g);
		spec = 0.40;
	}

	// Height-graded Teyvat atmosphere: cool cerulean bounce near lake level, sunlit gold near Cathedral spires
	vec3 teyvat_tint = mix(vec3(0.96, 0.98, 1.03), vec3(1.03, 1.01, 0.97), smoothstep(0.0, 42.0, v_world_pos.y));
	float micro_ao = mix(1.0, 0.90 + 0.18 * arm.r, 0.42 * detail_fade);

	// Soft Genshin sky-Fresnel edge lift on upper architecture & Barbatos marble
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fres = pow(clamp(1.0 - max(dot(normalize(v_world_norm), view_dir), 0.0), 0.0, 1.0), 3.6);
	float sun_facing = smoothstep(-0.2, 0.6, dot(normalize(v_world_norm), normalize(main_light_direction)));
	vec3 sky_rim = mix(vec3(0.58, 0.80, 1.0), vec3(1.0, 0.95, 0.84), sun_facing) * fres * (surface_kind == 3 ? 0.14 : 0.06);

	ALBEDO = clamp(vibrant * micro_ao * teyvat_tint, vec3(0.0), vec3(1.0));
	if (use_custom_normal) {
		vec3 cn = texture(custom_normal_tex, UV).rgb;
		NORMAL_MAP = mix(cn, micro_n, 0.25 * detail_fade);
		NORMAL_MAP_DEPTH = 0.95;
	} else {
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), micro_n, n_str);
		NORMAL_MAP_DEPTH = 0.82;
	}
	ROUGHNESS = clamp(rough, 0.12, 0.96);
	METALLIC = metal;
	SPECULAR = spec;
	AO = mix(1.0, arm.r, 0.26 * detail_fade);
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = emit + sky_rim;
}
