// Gen-3 Authentic HoYoverse Forward+ Toon Common Library for Nahida (纳西妲)
// Shared by toon.gdshader (Forward+ light()), toon_doublesided.gdshader (Forward+ light()),
// and brow_showthrough.gdshader (unshaded overlay pass — full signature compatibility preserved!)

// ---- General ----
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool is_day = true;
uniform bool double_sided = false;

// ---- Gen-3 Daylight ACES Calibration & HoYoverse Fidelity ----
uniform float albedo_exposure = 0.72;
uniform float shadow_depth = 0.82;
uniform vec3 shadow_tint : source_color = vec3(0.84, 0.94, 1.00);
uniform float chroma_boost = 1.15;
uniform float specular_cap = 0.28;

// ---- Shadow ----
uniform sampler2D light_map : filter_linear, repeat_enable;
uniform vec3 light_direction_multiplier = vec3(1.0, 0.5, 1.0);
uniform float shadow_offset = 0.1;
uniform float shadow_smoothness = 0.4;
uniform vec3 shadow_color = vec3(0.94, 0.97, 1.00);
uniform sampler2D shadow_ramp : source_color, filter_linear, repeat_disable;
uniform bool use_custom_material_type = false;
uniform float custom_material_type = 1.0;

// ---- Emission (Selective Dendro Gem / Ornament Glow) ----
uniform bool use_emission = false;
uniform float emission_intensity = 1.38;
uniform vec3 emission_tint : source_color = vec3(0.74, 1.0, 0.46);

// ---- Normal ----
uniform bool use_normal_map = false;
uniform sampler2D normal_map : filter_linear_mipmap_anisotropic, repeat_enable;

// ---- Face ----
uniform bool is_face = false;
uniform vec3 face_direction = vec3(0.0, 0.0, 1.0);
uniform float face_shadow_offset = 0.04;
uniform vec4 face_blush_color : source_color = vec4(1.0, 0.68, 0.65, 1.0);
uniform float face_blush_strength = 0.28;
uniform sampler2D face_light_map : filter_linear, repeat_enable;
uniform sampler2D face_shadow_tex : filter_linear, repeat_enable;

// ---- Specular & Hair Angel-Ring ----
uniform bool use_specular = false;
uniform float specular_smoothness = 14.0;
uniform float nonmetallic_intensity = 0.14;
uniform float metallic_intensity = 1.50;
uniform sampler2D metal_map : source_color, filter_linear, repeat_enable;
uniform bool is_hair = false;
uniform float hair_ring_intensity = 0.28;

// ---- Rim Light (kept for .tres compatibility; primary HSR rim is Pass 3 depth-buffer rim.gdshader) ----
uniform bool use_rim = false;
uniform float rim_offset = 5.0;
uniform float rim_threshold = 0.5;
uniform float rim_intensity = 0.14;

// ---- Combat Hit Flash (per-bot smooth decay) ----
uniform float flash_amount = 0.0;
uniform vec3 flash_color = vec3(1.38, 0.86, 0.36);

// 主光方向（指向光源），由 project.godot 全局 uniform 提供
global uniform vec3 main_light_direction;

varying vec3 world_pos;
varying vec3 world_tangent;
varying vec3 world_bitangent;
varying vec3 world_normal;
varying vec2 base_uv;
varying vec2 back_uv;
varying vec4 v_vert_color;
varying vec3 v_face_fwd_vs;
varying vec3 v_face_side_vs;
varying vec3 v_world_up_vs;
varying vec3 v_main_l_vs;
varying vec3 v_raw_normal_vs;
varying float v_cloth_mask;

#include "npr_math.gdshaderinc"
#include "cloth_shading.gdshaderinc"
#include "npr_lighting.gdshaderinc"
#include "avatar_detail.gdshaderinc"
varying vec3 contact_delta_ws;
varying vec3 v_hair_up;
#include "garment_fit.gdshaderinc"

void vertex() {
	v_hair_up = safe_normalize(mat3(MODELVIEW_MATRIX) * head_axis(outfit_lids, vec3(0.0, 1.0, 0.0)));
	vec3 fitted = fit_costume(VERTEX, CUSTOM1);
	contact_delta_ws = mat3(MODEL_MATRIX) * (fitted - VERTEX);
	VERTEX = fitted;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = safe_normalize(MODEL_NORMAL_MATRIX * NORMAL);
	world_tangent = safe_normalize(MODEL_NORMAL_MATRIX * TANGENT);
	world_bitangent = safe_normalize(MODEL_NORMAL_MATRIX * BINORMAL);
	base_uv = UV;
	back_uv = UV2;
	v_vert_color = COLOR;

	// Precompute view-space basis vectors in vertex() so void light() needs ZERO matrix built-ins!
	vec3 f_world = safe_normalize(vec3(face_direction.x, 0.0, face_direction.z));
	vec3 f_side_world = vec3(-f_world.z, 0.0, f_world.x);
	v_face_fwd_vs = safe_normalize((VIEW_MATRIX * vec4(f_world, 0.0)).xyz);
	v_face_side_vs = safe_normalize((VIEW_MATRIX * vec4(f_side_world, 0.0)).xyz);
	v_world_up_vs = safe_normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_main_l_vs = safe_normalize((VIEW_MATRIX * vec4(main_light_direction, 0.0)).xyz);
	v_raw_normal_vs = safe_normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_cloth_mask = clamp(CUSTOM1.z, 0.0, 1.0);
}

// Half-Lambert + Baked Vertex/Lightmap AO (rotation-invariant dot product works identically in view or world space)
float get_shadow(vec3 normal_v, vec3 light_dir, float ao_factor) {
	float ndotl = dot(normal_v, light_dir);
	float half_lambert = 0.5 * ndotl + 0.5;
	float shadow = clamp(2.0 * half_lambert * ao_factor, 0.0, 1.0);
	return mix(shadow, 1.0, step(0.9, ao_factor));
}

// Pure view-space HoYoverse Face SDF + Peach-Coral SSS Terminator
float get_face_shadow_vs_with_sss(vec2 uv, vec3 l_vs, out float sss_band) {
	vec3 l_horiz = l_vs - v_world_up_vs * dot(l_vs, v_world_up_vs);
	float l_len = length(l_horiz);
	l_horiz = (l_len > 0.001) ? (l_horiz / l_len) : safe_normalize(v_face_fwd_vs);

	float fdotl = dot(safe_normalize(v_face_fwd_vs), l_horiz);
	float fcrossl = dot(safe_normalize(v_face_side_vs), l_horiz);

	float face_shadow_map = face_field(face_light_map, uv, fcrossl);
	float threshold = -0.5 * fdotl + 0.5 + face_shadow_offset;
	float face_shadow_val = smoothstep(threshold - 0.028, threshold + 0.028, face_shadow_map);

	sss_band = smoothstep(threshold - 0.095, threshold, face_shadow_map)
		* (1.0 - smoothstep(threshold, threshold + 0.075, face_shadow_map));

	float face_mask = textureLod(face_shadow_tex, uv, 0.0).a;
	sss_band *= (1.0 - face_mask);
	return mix(face_shadow_val, 1.0, face_mask);
}

// Evaluate calibrated shadow base color (ramp_t = 0) and sunlit warm key color
void get_shadow_endpoints(float material, float day, out vec3 deep_shadow_col, out vec3 warm_key_col) {
	float index = 4.0;
	index = mix(index, 1.0, step(0.2, material));
	index = mix(index, 2.0, step(0.4, material));
	index = mix(index, 0.0, step(0.6, material));
	index = mix(index, 3.0, step(0.8, material));

	float row_v = 1.0 - (index / 10.0 + 0.5 * day + 0.05);
	vec3 ramp_dark = textureLod(shadow_ramp, vec2(0.04, row_v), 0.0).rgb;
	vec3 tinted_dark = ramp_dark * shadow_color * shadow_tint;
	warm_key_col = is_face ? vec3(1.03, 1.005, 0.985) : vec3(1.045, 1.02, 0.975);
	deep_shadow_col = mix(warm_key_col, tinted_dark, shadow_depth);
}

vec3 get_shadow_color(float shadow, float material, float day) {
	float index = 4.0;
	index = mix(index, 1.0, step(0.2, material));
	index = mix(index, 2.0, step(0.4, material));
	index = mix(index, 0.0, step(0.6, material));
	index = mix(index, 3.0, step(0.8, material));

	float range_min = 0.5 + shadow_offset - max(shadow_smoothness, 0.001);
	float range_max = 0.5 + shadow_offset;
	float ramp_t = smoothstep(range_min, range_max, shadow);
	vec2 ramp_uv = vec2(ramp_t, index / 10.0 + 0.5 * day + 0.05);
	ramp_uv.y = 1.0 - ramp_uv.y;
	vec3 shadow_ramp_col = textureLod(shadow_ramp, ramp_uv, 0.0).rgb;

	vec3 tinted_ramp = shadow_ramp_col * shadow_color * shadow_tint;
	vec3 warm_key = is_face ? vec3(1.03, 1.005, 0.985) : vec3(1.045, 1.02, 0.975);
	vec3 shadow_col = mix(warm_key, tinted_ramp, shadow_depth);
	shadow_col = mix(shadow_col, warm_key, smoothstep(0.86, 1.0, ramp_t));
	return shadow_col;
}

// View-space Blinn-Phong + MetalMap MatCap with soft-knee ACES cap
vec3 get_specular_vs(vec3 normal_vs, vec3 light_vs, vec3 albedo, vec3 light_map_rgb, vec3 view_vs) {
	vec3 h = safe_normalize(light_vs + view_vs);
	float ndoth = dot(normal_vs, h);
	float blinn_phong = pow(clamp(ndoth, 0.0, 1.0), max(specular_smoothness, 0.001));

	vec2 matcap_uv = 0.5 * normal_vs.xy + 0.5;
	matcap_uv.y = 1.0 - matcap_uv.y;
	vec3 metal_map_col = textureLod(metal_map, matcap_uv, 0.0).rgb;

	vec3 non_metallic = vec3(smoothstep(0.95, 1.18, light_map_rgb.b + blinn_phong) * light_map_rgb.r * nonmetallic_intensity);
	vec3 metallic = blinn_phong * light_map_rgb.b * albedo * metal_map_col * metallic_intensity;
	vec3 raw_spec = mix(non_metallic, metallic, step(0.88, light_map_rgb.r));

	float peak = max(raw_spec.r, max(raw_spec.g, raw_spec.b));
	return raw_spec * (specular_cap / (specular_cap + peak + 1e-4));
}

// Next-gen Genshin/HSR Hair Angel-Ring Specular Band + Sunlit Backlit Silk Halo (pure view space)
vec3 get_hair_angel_ring_vs(vec3 normal_vs, vec3 light_vs, vec3 view_vs, float spec_mask, vec2 uv, float detail) {
	float ndotl = dot(normal_vs, light_vs);
	float ndotv = max(dot(normal_vs, view_vs), 0.0);
	float strand_wave = 0.036 * sin(uv.x * 74.0 + uv.y * 10.0) + 0.020 * sin(uv.x * 150.0) + 0.010 * sin(uv.x * 290.0);
	float band = hair_band(normal_vs, safe_normalize(v_hair_up), light_vs, view_vs, strand_wave, 0.24, detail);
	float mask = band * smoothstep(0.08, 0.55, spec_mask);
	mask *= smoothstep(-0.25, 0.45, ndotl) * smoothstep(0.12, 0.52, ndotv);
	float b_rim = hair_backlit_rim(normal_vs, view_vs, light_vs, 0.72);
	return vec3(0.95, 1.00, 0.94) * (mask * hair_ring_intensity * 1.18 + b_rim * 0.24);
}

float get_rim(vec3 normal_v, vec3 view_v) {
	float ndotv = dot(normal_v, view_v);
	float fresnel = pow(clamp(1.0 - ndotv, 0.0, 1.0), 5.0);
	return rim_intensity * fresnel;
}

// Enhance Nahida's signature 4-leaf clover emerald eyes (Hair atlas top-left UV [0.012..0.125] x [0.078..0.192])
void enhance_nahida_emerald_eye(vec2 uv, inout vec3 albedo, inout vec3 eye_emis, out float is_eye_mask) {
	is_eye_mask = 0.0;
	if (!is_hair) {
		return;
	}
	is_eye_mask = step(uv.x, 0.165) * step(uv.y, 0.225);
	if (is_eye_mask < 0.5) {
		return;
	}
	vec2 ep = vec2((uv.x - 0.068) / 0.056, (uv.y - 0.135) / 0.056);
	float r = length(ep);
	float lid_top = inv_smoothstep(-0.78, -0.18, ep.y - 0.16 * ep.x * ep.x);
	float limbal = smoothstep(0.76, 0.98, r);
	albedo *= mix(vec3(1.06, 1.08, 1.02), vec3(0.42, 0.58, 0.46), lid_top * 0.70);
	albedo *= mix(vec3(1.0), vec3(0.45, 0.62, 0.50), limbal * 0.55);

	float lower_arc = smoothstep(0.10, 0.56, ep.y) * smoothstep(0.22, 0.52, r) * (1.0 - smoothstep(0.74, 0.96, r));
	float clover_core = (1.0 - smoothstep(0.06, 0.32, r)) * smoothstep(0.42, 0.78, albedo.g);
	float catch1 = 1.0 - smoothstep(0.12, 0.27, length(ep - vec2(-0.34, -0.34)));
	float catch2 = 1.0 - smoothstep(0.07, 0.17, length(ep - vec2(0.32, 0.36)));
	eye_emis += (vec3(0.30, 0.78, 0.26) * lower_arc * 0.58 + vec3(0.52, 0.94, 0.40) * clover_core * 0.34) * albedo_exposure;
	eye_emis += vec3(0.96, 1.00, 0.93) * (catch1 * 0.42 + catch2 * 0.30);
}

// Forward+ fragment stage preparation (used by toon.gdshader & toon_doublesided.gdshader)
void eval_nahida_fragment(
	vec2 uv,
	vec3 raw_normal_ws,
	float curve, vec4 light_map_col,
	out vec3 out_base_exp,
	out vec3 out_shadow_floor,
	out vec3 out_emis,
	out vec3 out_normal_ws
) {
	vec4 base_map_col = texture(base_map, uv);
	vec3 albedo = portrait_color(base_map, uv, base_map_col.rgb) * base_color.rgb;
	vec2 phase = vec2(uv.x + uv.y * 0.25, uv.y - uv.x * 0.25) * 730.0;
	vec2 warp_dx = dFdx(phase);
	vec2 warp_dy = dFdy(phase);
	vec2 widths = abs(warp_dx) + abs(warp_dy);
	vec3 dp_dx = dFdx(world_pos);
	vec3 dp_dy = dFdy(world_pos);
	vec3 shift_dx = dFdx(contact_delta_ws);
	vec3 shift_dy = dFdy(contact_delta_ws);
	vec2 footprint = fwidth(uv);
	if (is_hair) albedo *= 1.0 + 0.046 * strand_fibres(uv, footprint);
	float alpha = base_map_col.a;
	vec3 portrait_emis = vec3(0.0);

	if (is_face) {
		albedo *= vec3(1.00, 0.985, 0.968);
		albedo = mix(albedo, face_blush_color.rgb, clamp(face_blush_strength * alpha, 0.0, 0.55));
		// Delicate cool-mint forehead fringe cast shadow under Nahida's white bangs (upper UV y < 0.23)
		float fringe = inv_smoothstep(0.11, 0.235, uv.y + 0.008 * cos((uv.x - 0.5) * 34.0));
		albedo *= mix(vec3(1.0), vec3(0.93, 0.90, 0.94), fringe * 0.34);
		// Subtle nose-tip micro-shadow & delicate warm coral lip gloss glint
		vec2 nose_d = (uv - vec2(0.500, 0.352)) / vec2(0.016, 0.014);
		albedo *= mix(vec3(1.0), vec3(0.89, 0.74, 0.75), 0.28 * exp(-dot(nose_d, nose_d)));
		vec2 lip_g = (uv - vec2(0.496, 0.558)) / vec2(0.022, 0.008);
		portrait_emis += vec3(0.036, 0.028, 0.030) * exp(-dot(lip_g, lip_g));
	}

	float luma = dot(albedo, vec3(0.2126, 0.7152, 0.0722));
	albedo = max(vec3(0.0), mix(vec3(luma), albedo, chroma_boost));

	out_normal_ws = raw_normal_ws;
	if (use_normal_map) {
		// Packed XY, native +Y import. Blue is not tangent-space Z.
		vec2 xy = texture(normal_map, uv).rg * 2.0 - 1.0;
		float z = sqrt(max(1.0 - dot(xy, xy), 0.0));
		vec3 normal_ts = safe_normalize(vec3(xy, z));
		out_normal_ws = safe_normalize(world_tangent * normal_ts.x + world_bitangent * normal_ts.y + raw_normal_ws * normal_ts.z);
	}

	out_emis = portrait_emis;
	float is_eye_mask = 0.0;
	enhance_nahida_emerald_eye(uv, albedo, out_emis, is_eye_mask);

	if (use_emission) {
		float gem_mask = smoothstep(0.22, 0.70, alpha) * (1.0 - is_eye_mask);
		out_emis += albedo * emission_tint * emission_intensity * gem_mask;
	}

	float material = mix(light_map_col.a, custom_material_type, float(use_custom_material_type));
	vec3 deep_shadow_col;
	vec3 warm_key_col;
	get_shadow_endpoints(material, is_day ? 1.0 : 0.0, deep_shadow_col, warm_key_col);

	float face_sign = (dot(raw_normal_ws, world_normal) >= 0.0) ? 1.0 : -1.0;
	float cloth_w = (!is_face && !is_hair) ? v_cloth_mask : 0.0;
	if (cloth_w > 0.01) {
		vec2 yarn = vec2(thread_wave(phase.x, widths.x), thread_wave(phase.y, widths.y));
		albedo *= 1.0 + dot(yarn, vec2(0.020, 0.014)) * cloth_w;
		out_normal_ws = fold_cloth_normal(out_normal_ws, dp_dx, dp_dy, shift_dx, shift_dy);
		out_normal_ws = woven_normal(out_normal_ws, dp_dx, dp_dy, warp_dx, warp_dy, yarn, 0.042 * cloth_w);
		vec2 folds = fold_weights(curve * face_sign) * cloth_w;
		albedo *= mix(vec3(1.0), vec3(0.80, 0.90, 0.83), folds.x * 0.42);
		albedo *= 1.0 + 0.066 * folds.y;
	}

	out_base_exp = albedo * albedo_exposure;
	float floor_bounce = 1.0 - smoothstep(-0.82, 0.22, out_normal_ws.y);
	vec3 bounce_fill = is_face ? vec3(0.032, 0.038, 0.048) : vec3(0.052, 0.072, 0.095);
	out_shadow_floor = out_base_exp * (deep_shadow_col + bounce_fill * floor_bounce);

	if (is_eye_mask > 0.5) {
		out_shadow_floor = mix(out_shadow_floor, albedo * 0.84, is_eye_mask);
	}
}

// Pure view-space Forward+ custom light() cel factors (Godot 4.4 automatically multiplies DIFFUSE_LIGHT * ALBEDO!)
void eval_nahida_light_vs(
	vec2 uv,
	vec3 base_albedo_exp,
	vec3 normal_vs,
	vec3 view_vs,
	vec3 l_vs,
	float real_shadow,
	vec3 vertex_color,
	vec2 response, vec4 light_map_col,
	out vec3 out_diff_factor,
	out vec3 out_spec_add
) {
	// Flatten light Y elevation identically to light_direction_multiplier.y in view space
	float ly = dot(l_vs, v_world_up_vs);
	vec3 l_flat_vs = safe_normalize(l_vs - v_world_up_vs * (ly * (1.0 - light_direction_multiplier.y)));

	float material = mix(light_map_col.a, custom_material_type, float(use_custom_material_type));
	float is_eye_iris = is_hair ? (step(uv.x, 0.165) * step(uv.y, 0.225)) : 0.0;

	vec3 deep_shadow_col;
	vec3 warm_key_col;
	get_shadow_endpoints(material, is_day ? 1.0 : 0.0, deep_shadow_col, warm_key_col);

	float shadow;
	float sss_band = 0.0;
	if (is_face) {
		float sdf_sss = 0.0;
		float sdf_val = get_face_shadow_vs_with_sss(uv, l_flat_vs, sdf_sss);
		float face_mask = textureLod(face_shadow_tex, uv, 0.0).a;
		float safe_cast = mix(real_shadow, 1.0, max(face_mask, smoothstep(0.60, 0.72, uv.y)));
		shadow = sdf_val * mix(0.30, 1.0, safe_cast);
		sss_band = skin_boundary(sdf_sss, sdf_val, safe_cast);
	} else {
		float ao_factor = light_map_col.g * pow(max(vertex_color.r, 0.001), 1.0 / 2.2);
		float raw_sh = get_shadow(normal_vs, l_flat_vs, ao_factor);
		shadow = raw_sh * mix(0.32, 1.0, real_shadow);
		float range_mid = 0.5 + shadow_offset - shadow_smoothness * 0.5;
		sss_band = smoothstep(range_mid - 0.14, range_mid, shadow)
			* (1.0 - smoothstep(range_mid, range_mid + 0.14, shadow));
	}

	vec3 full_shadow_col = get_shadow_color(shadow, material, is_day ? 1.0 : 0.0);
	if (is_face) {
		float plane_shade = mix(0.93, 1.0, smoothstep(-0.30, 0.55, dot(normal_vs, l_flat_vs)));
		full_shadow_col *= mix(vec3(1.0, 0.94, 0.92), vec3(1.0), plane_shade);
	}

	vec3 sss_tint = is_face ? vec3(0.18, 0.072, 0.056) : (is_hair ? vec3(0.095, 0.145, 0.075) : vec3(0.11, 0.135, 0.085));
	out_diff_factor = max(full_shadow_col - deep_shadow_col, vec3(0.0)) + sss_tint * sss_band * (1.0 - is_eye_iris);

	out_spec_add = vec3(0.0);
	if (use_specular) {
		vec3 raw_albedo = base_albedo_exp / max(albedo_exposure, 0.01);
		out_spec_add = get_specular_vs(normal_vs, l_flat_vs, raw_albedo, light_map_col.rgb, view_vs) * albedo_exposure;
		if (is_hair) {
			float not_eye = 1.0 - step(uv.x, 0.17) * step(uv.y, 0.23);
			out_spec_add += get_hair_angel_ring_vs(normal_vs, l_flat_vs, view_vs, light_map_col.b, uv, response.y) * albedo_exposure * not_eye;
		}
		out_spec_add *= mix(0.28, 1.0, real_shadow);
	}

	// Botanical emerald-gold dual-lobe velvet sheen + backlit translucent SSS on Nahida's lotus petals & 5x5 LeafCape
	if (!is_face && !is_hair && v_cloth_mask > 0.01) {
		float ndv = max(dot(normal_vs, view_vs), 0.0);
		float ndl = dot(normal_vs, l_flat_vs);
		float nh = dot(normal_vs, safe_normalize(l_flat_vs + view_vs));
		float sheen = velvet_sheen(ndv, ndl, response.x);
		out_spec_add += vec3(0.76, 1.00, 0.68) * sheen * v_cloth_mask * 0.19 * real_shadow * albedo_exposure;
		out_spec_add += vec3(0.095, 0.125, 0.078) * satin_lobe(nh, response.x, 18.0) * real_shadow * v_cloth_mask;
		float back_view = pow(clamp(dot(-l_flat_vs, view_vs), 0.0, 1.0), 2.4);
		float back_side = smoothstep(-0.45, 0.35, -ndl);
		float edge_trans = 0.36 + 0.64 * pow(clamp(1.0 - ndv, 0.0, 1.0), 1.65);
		out_spec_add += vec3(0.68, 1.00, 0.58) * back_view * back_side * edge_trans * v_cloth_mask * 0.30 * albedo_exposure;
	}

	if (is_eye_iris > 0.5) {
		vec3 h = safe_normalize(l_flat_vs + view_vs);
		float eye_glint = smoothstep(0.86, 0.97, max(dot(normal_vs, h), 0.0)) * real_shadow * 0.16;
		out_diff_factor *= 0.28;
		out_spec_add += vec3(0.95, 1.00, 0.92) * eye_glint;
	}
}

// Single-pass shading for brow_showthrough.gdshader (unshaded overlay pass)
vec3 compute_toon_shading(vec2 uv, vec3 normal_ws, vec3 view_dir, vec3 vertex_color, mat3 view_mat) {
	vec3 base_exp;
	vec3 shadow_floor;
	vec3 emis;
	vec3 mapped_n;
	vec4 light_sample = texture(light_map, uv);
	eval_nahida_fragment(uv, normal_ws, 0.0, light_sample, base_exp, shadow_floor, emis, mapped_n);
	vec3 normal_vs = safe_normalize(view_mat * mapped_n);
	vec3 view_vs = safe_normalize(view_mat * view_dir);
	vec3 l_vs = safe_normalize(v_main_l_vs);
	vec3 diff_f;
	vec3 spec_add;
	eval_nahida_light_vs(uv, base_exp, normal_vs, view_vs, l_vs, 1.0, vertex_color, vec2(0.0), light_sample, diff_f, spec_add);
	vec3 rim = vec3(0.0);
	if (use_rim) {
		rim = base_exp * min(get_rim(mapped_n, view_dir), 0.14);
	}
	vec3 final_col = shadow_floor + base_exp * diff_f + spec_add + rim + emis;
	return mix(final_col, flash_color, clamp(flash_amount, 0.0, 1.0));
}
