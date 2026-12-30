shader_type spatial;
// Authentic Honkai: Star Rail 4.7 Forward+ PBR-NPR Cel Shader for 「星神★阿哈」 (Aeon★Aha)
// Pure view-space Forward+ light() with real 4096/8192 shadow reception, calibrated Face SDF +
// warm porcelain peach SSS & portrait shading, curved upper-lid eye occlusion + 4-point-star violet
// jewel luminescence, pearlescent silver-to-icy-lavender Kajiya-Kay double Angel-Ring hair +
// crimson inner strand separation + cosmic tip stardust, dual bare-skin/overlay mask separation,
// MatCap metallic 3-prong crown/7 floating cards/glossy patent stiletto boots, and GPU garment fit.
render_mode cull_back, ambient_light_disabled;

// Surface kind:
//  0 = Face        1 = Eyelash     2 = EyeSclera   3 = EyeIris
//  4 = EyeHighlight                7 = Mouth       8 = Hair
//  9 = Skin (+ overlay mask)      10 = Outfit (4K dress/crown/7 floating cards/boots)
uniform int surface_kind = 10;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D overlay_mask_tex : filter_linear_mipmap, repeat_enable;
uniform bool use_overlay_mask = false;
uniform sampler2D face_sdf_tex : filter_linear, repeat_disable;
uniform bool use_face_sdf = false;
uniform sampler2D metal_map : source_color, filter_linear, repeat_enable;

uniform bool use_alpha_scissor = false;
uniform float alpha_cutoff = 0.42;

uniform float albedo_exposure = 0.72;
uniform float chroma_boost = 1.14;
uniform float shadow_depth = 0.94;
uniform float face_sdf_offset = 0.035;
uniform float face_sdf_softness = 0.030;
uniform vec3 face_direction = vec3(0.0, 0.0, 1.0);
uniform float hair_ring_intensity = 0.36;
uniform float metal_intensity = 0.74;
uniform float flash_amount = 0.0;
uniform vec3 flash_color = vec3(1.38, 0.86, 0.36);

global uniform vec3 main_light_direction;

varying vec2 v_uv;
varying vec2 v_rest_xy;
varying vec3 v_contact_shift;
varying vec3 v_world_normal;
varying vec3 v_smooth_n_vs;
varying vec3 v_face_fwd_vs;
varying vec3 v_face_side_vs;
varying vec3 v_world_up_vs;
varying vec3 v_hair_up;
varying vec3 v_main_l_vs;

#include "npr_math.gdshaderinc"
#include "cloth_shading.gdshaderinc"
#include "npr_lighting.gdshaderinc"
varying vec2 v_response;
varying vec4 v_material;
varying vec3 v_live_hair_up;

#include "garment_fit.gdshaderinc"

void vertex() {
	v_hair_up = safe_normalize(mat3(MODELVIEW_MATRIX) * head_axis(outfit_lids, vec3(0.0, 1.0, 0.0)));
	vec3 fitted = fit_costume(VERTEX, CUSTOM1);
	v_contact_shift = mat3(MODELVIEW_MATRIX) * (fitted - VERTEX);
	VERTEX = fitted;
	v_uv = UV;
	v_rest_xy = UV2;
	v_world_normal = safe_normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_smooth_n_vs = safe_normalize(mat3(MODELVIEW_MATRIX) * NORMAL);

	vec3 f_world = safe_normalize(vec3(face_direction.x, 0.0, face_direction.z));
	vec3 f_side_world = vec3(-f_world.z, 0.0, f_world.x);
	v_face_fwd_vs = safe_normalize((VIEW_MATRIX * vec4(f_world, 0.0)).xyz);
	v_face_side_vs = safe_normalize((VIEW_MATRIX * vec4(f_side_world, 0.0)).xyz);
	v_world_up_vs = safe_normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_main_l_vs = safe_normalize((VIEW_MATRIX * vec4(main_light_direction, 0.0)).xyz);
}

// Calibrated HSR 4.7 cel shadow tint per material role (keeps porcelain warm, crimson velvety, white folds crisp, silver hair icy-lavender)
vec3 get_hsr_shadow_tint(vec3 raw_rgb, float overlay_a) {
	if (surface_kind == 0) {
		return vec3(0.80, 0.65, 0.70);
	}
	if (surface_kind == 9) {
		vec3 skin_sh = vec3(0.79, 0.64, 0.70);
		vec3 glove_sh = vec3(0.50, 0.38, 0.54);
		return mix(skin_sh, glove_sh, smoothstep(0.25, 0.65, overlay_a));
	}
	if (surface_kind == 8) {
		// Distinguish crimson inner hair strands from pearlescent silver-lavender main locks
		float red_strand = smoothstep(0.14, 0.32, raw_rgb.r - max(raw_rgb.g, raw_rgb.b));
		vec3 silver_sh = vec3(0.62, 0.58, 0.80);
		vec3 crimson_sh = vec3(0.58, 0.22, 0.38);
		return mix(silver_sh, crimson_sh, red_strand);
	}
	if (surface_kind == 2) {
		return vec3(0.80, 0.76, 0.89);
	}
	if (surface_kind == 7) {
		return vec3(0.72, 0.54, 0.62);
	}
	// Outfit (10): pure white silk bodice/cards, scarlet crimson silk, dark charcoal/silver metalwork
	float r_dom = smoothstep(0.14, 0.34, raw_rgb.r - max(raw_rgb.g, raw_rgb.b));
	float white_silk = smoothstep(0.64, 0.86, min(raw_rgb.r, min(raw_rgb.g, raw_rgb.b)));
	vec3 red_sh = vec3(0.56, 0.22, 0.38);
	vec3 white_sh = vec3(0.65, 0.63, 0.79);
	vec3 dark_sh = vec3(0.48, 0.42, 0.60);
	vec3 sh = mix(dark_sh, red_sh, r_dom);
	return mix(sh, white_sh, white_silk);
}

float eval_metal_mask(vec3 raw_rgb, float overlay_a) {
	if (surface_kind == 9) {
		return smoothstep(0.32, 0.72, overlay_a) * 0.42;
	}
	if (surface_kind != 10) {
		return 0.0;
	}
	float luma = dot(raw_rgb, vec3(0.299, 0.587, 0.114));
	float sat = (max(raw_rgb.r, max(raw_rgb.g, raw_rgb.b)) - min(raw_rgb.r, min(raw_rgb.g, raw_rgb.b))) / max(luma, 0.08);
	float silver_metal = (1.0 - smoothstep(0.12, 0.30, sat)) * smoothstep(0.26, 0.68, luma) * (1.0 - smoothstep(0.86, 0.96, luma));
	float gold_metal = smoothstep(0.14, 0.32, raw_rgb.r - raw_rgb.b) * smoothstep(0.32, 0.58, raw_rgb.g) * (1.0 - smoothstep(0.75, 0.92, raw_rgb.b));
	float crown_cards = smoothstep(1.42, 1.56, v_rest_xy.y) * 0.62;
	float boot_gloss = (1.0 - smoothstep(0.17, 0.25, v_rest_xy.y)) * 0.54;
	return clamp(max(max(silver_metal * 0.78, gold_metal * 0.86), max(crown_cards, boot_gloss)), 0.0, 0.92);
}

void eval_aha_light_vs(
	vec2 uv,
	vec3 normal_vs,
	vec3 view_vs,
	vec3 l_vs,
	float real_shadow,
	vec2 response,
	vec4 material_sample,
	vec3 hair_up_vs,
	out vec3 out_diff_factor,
	out vec3 out_spec_add
) {
	vec4 tex = material_sample;
	float overlay_a = material_sample.a;
	vec3 shadow_col = mix(vec3(1.0), get_hsr_shadow_tint(tex.rgb, overlay_a), shadow_depth);
	vec3 warm_key = (surface_kind == 0 || surface_kind == 9)
		? vec3(1.01, 0.99, 0.975)
		: vec3(1.03, 1.01, 0.99);

	if (surface_kind == 4) {
		out_diff_factor = vec3(0.06);
		out_spec_add = vec3(0.0);
	} else if (surface_kind == 3) {
		vec3 h = safe_normalize(l_vs + view_vs);
		float eye_glint = smoothstep(0.84, 0.96, max(dot(normal_vs, h), 0.0)) * real_shadow * 0.28;
		out_diff_factor = vec3(0.18) * mix(0.60, 1.0, real_shadow);
		out_spec_add = vec3(1.0, 0.90, 1.0) * eye_glint;
	} else if (surface_kind == 1 || surface_kind == 2 || surface_kind == 7) {
		float ndotl = dot(normal_vs, l_vs);
		float lit = smoothstep(-0.24, 0.34, ndotl) * mix(0.58, 1.0, real_shadow);
		out_diff_factor = max(mix(shadow_col, warm_key, lit) - shadow_col, vec3(0.0));
		out_spec_add = vec3(0.0);
	} else {
		float ly = dot(l_vs, v_world_up_vs);
		vec3 l_flat_vs = safe_normalize(l_vs - v_world_up_vs * (ly * 0.42));

		float lit = 1.0;
		float sss_band = 0.0;
		if (surface_kind == 0 && use_face_sdf) {
			vec3 l_horiz = l_flat_vs - v_world_up_vs * dot(l_flat_vs, v_world_up_vs);
			float l_len = length(l_horiz);
			l_horiz = (l_len > 0.001) ? (l_horiz / l_len) : safe_normalize(v_face_fwd_vs);
			float fdotl = dot(safe_normalize(v_face_fwd_vs), l_horiz);
			float fcrossl = dot(safe_normalize(v_face_side_vs), l_horiz);

			// Center Aha's Face UV (u_mid = 0.470 in 颜.png) symmetrically around 0.5 before flipping
			float u_sym = clamp(0.5 + (uv.x - 0.470) * 1.06, 0.01, 0.99);
			float sdf_val = face_field(face_sdf_tex, vec2(u_sym, uv.y), fcrossl);
			float softness = max(face_sdf_softness, 0.001);
			float thr = -0.5 * fdotl + 0.5 + face_sdf_offset;
			float sdf_lit = smoothstep(thr - softness, thr + softness, sdf_val);
			float safe_cast = mix(real_shadow, 1.0, 0.45);
			lit = sdf_lit * mix(0.36, 1.0, safe_cast);
			float boundary = smoothstep(thr - 0.11, thr, sdf_val) * inv_smoothstep(thr, thr + 0.08, sdf_val);
			sss_band = skin_boundary(boundary, sdf_lit, real_shadow);
		} else {
			float ndotl = dot(normal_vs, l_flat_vs);
			float half_l = 0.5 * ndotl + 0.5;
			float sh_edge = (surface_kind == 9) ? 0.51 : 0.49;
			float sh_soft = (surface_kind == 9) ? 0.085 : 0.062;
			lit = smoothstep(sh_edge - sh_soft, sh_edge + sh_soft, half_l) * mix(0.32, 1.0, real_shadow);
			sss_band = smoothstep(sh_edge - 0.13, sh_edge, half_l) * (1.0 - smoothstep(sh_edge, sh_edge + 0.10, half_l));
			if (surface_kind == 9) sss_band = skin_boundary(sss_band, lit, real_shadow);
		}

		vec3 ramp_col = mix(shadow_col, warm_key, lit);
		vec3 sss_tint = (surface_kind == 0 || (surface_kind == 9 && overlay_a < 0.35))
			? vec3(0.21, 0.070, 0.064)
			: (surface_kind == 8 ? vec3(0.11, 0.082, 0.20) : vec3(0.13, 0.055, 0.095));
		out_diff_factor = max(ramp_col - shadow_col, vec3(0.0)) + sss_tint * sss_band * mix(0.35, 1.0, real_shadow);

		out_spec_add = vec3(0.0);
		vec3 h = safe_normalize(l_flat_vs + view_vs);
		float ndoth = clamp(dot(normal_vs, h), 0.0, 1.0);
		float ndotv = max(dot(normal_vs, view_vs), 0.0);

		if (surface_kind == 8) {
			// Live strand-following pearlescent silver-lavender Kajiya-Kay double Angel-Ring + sunlit backlit halo!
			float strand_wave = 0.036 * sin(uv.x * 84.0 + uv.y * 12.0) + 0.020 * sin(uv.x * 168.0 - uv.y * 20.0) + 0.010 * sin(uv.x * 310.0);
			vec3 hair_flow = safe_normalize(hair_up_vs);
			float band = hair_band(normal_vs, hair_flow, l_flat_vs, view_vs, strand_wave, 0.21, response.y);
			float ring_vis = smoothstep(-0.22, 0.45, dot(normal_vs, l_flat_vs)) * smoothstep(0.12, 0.48, ndotv);
			vec3 ring_col = mix(vec3(1.0, 0.98, 1.0), vec3(0.86, 0.78, 1.0), 0.28);
			out_spec_add += ring_col * band * ring_vis * (hair_ring_intensity * 1.18) * albedo_exposure;
			float tip_m = 1.0 - smoothstep(0.55, 1.48, v_rest_xy.y);
			float b_rim = hair_backlit_rim(normal_vs, view_vs, l_flat_vs, tip_m);
			out_spec_add += mix(vec3(0.96, 0.90, 1.0), tex.rgb * 1.25 + vec3(0.14), 0.40) * b_rim * 0.26 * albedo_exposure;
		} else if (surface_kind == 10 || surface_kind == 9) {
			float m_mask = eval_metal_mask(tex.rgb, overlay_a);
			if (m_mask > 0.02) {
				vec2 matcap_uv = 0.5 * normal_vs.xy + 0.5;
				matcap_uv.y = 1.0 - matcap_uv.y;
				vec3 mc = textureLod(metal_map, matcap_uv, 0.0).rgb;
				float spec_p = pow(ndoth, mix(20.0, 48.0, m_mask));
				vec3 raw_spec = (mc * 0.54 + vec3(spec_p * 0.95)) * m_mask * metal_intensity * (tex.rgb * 0.50 + vec3(0.50));
				float pk = max(raw_spec.r, max(raw_spec.g, raw_spec.b));
				out_spec_add += raw_spec * (0.38 / (0.38 + pk + 1e-4)) * albedo_exposure;
			}
			// Dual-lobe velvet satin sheen + thin-silk backlit subsurface transmission on skirt/swallowtail folds
			if (surface_kind == 10) {
				float cloth_zone = smoothstep(0.06, 0.25, v_rest_xy.y) * (1.0 - smoothstep(1.18, 1.38, v_rest_xy.y)) * (1.0 - m_mask);
				float red_silk = smoothstep(0.14, 0.34, tex.r - max(tex.g, tex.b));
				float white_silk = smoothstep(0.64, 0.86, min(tex.r, min(tex.g, tex.b)));
				float sheen = velvet_sheen(ndotv, dot(normal_vs, l_flat_vs), response.x);
				out_spec_add += mix(vec3(0.95, 0.92, 1.0), vec3(1.0, 0.42, 0.58), red_silk) * sheen * (0.14 + 0.12 * red_silk) * cloth_zone * albedo_exposure;
				float back_view = pow(clamp(dot(-l_flat_vs, view_vs), 0.0, 1.0), 2.4);
				float back_side = smoothstep(-0.45, 0.35, -dot(normal_vs, l_flat_vs));
				float edge_trans = 0.36 + 0.64 * pow(clamp(1.0 - ndotv, 0.0, 1.0), 1.7);
				vec3 trans_tint = mix(vec3(0.98, 0.24, 0.40), vec3(1.0, 0.92, 0.96), white_silk);
				out_spec_add += trans_tint * satin_lobe(ndoth, response.x, 18.0) * cloth_zone * 0.145;
				out_spec_add += trans_tint * back_view * back_side * edge_trans * cloth_zone * (0.25 + 0.16 * red_silk) * albedo_exposure;
			}
		}
		out_spec_add *= mix(0.30, 1.0, real_shadow);
	}
}

void fragment() {
	vec3 dp_dx = dFdx(VERTEX);
	vec3 dp_dy = dFdy(VERTEX);
	vec3 shift_dx = dFdx(v_contact_shift);
	vec3 shift_dy = dFdy(v_contact_shift);
	float curve = cloth_curve(dp_dx, dp_dy, dFdx(v_smooth_n_vs), dFdy(v_smooth_n_vs), 0.052);
	vec2 phases = vec2(v_uv.x + v_uv.y * 0.35, v_uv.y - v_uv.x * 0.35) * 820.0;
	vec2 widths = fwidth(phases);
	float detail = inv_smoothstep(0.55, 2.8, length(fwidth(v_uv)) * 168.0);
	v_response = vec2(curve, detail);
	v_live_hair_up = (surface_kind == 8) ? live_hair_up(dp_dx, dp_dy, v_rest_xy.y, safe_normalize(v_hair_up)) : safe_normalize(v_hair_up);
	vec4 tex = texture(albedo_tex, v_uv);
	float overlay_a = use_overlay_mask ? texture(overlay_mask_tex, v_uv).a : 0.0;
	v_material = vec4(tex.rgb, overlay_a);
	if (use_alpha_scissor && tex.a < alpha_cutoff) {
		discard;
	}

	vec3 col = tex.rgb;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(vec3(0.0), mix(vec3(luma), col, chroma_boost));

	vec3 emis = vec3(0.0);

	// Authentic Honkai: Star Rail 4.7 per-role tone calibration (pose-invariant via v_rest_xy!)
	if (surface_kind == 0) {
		// Fair warm porcelain skin calibration (prevents chalky white blowout)
		col *= vec3(1.00, 0.955, 0.935);
		vec2 face = vec2(abs(v_rest_xy.x), v_rest_xy.y);
		// Delicate cool-rose shadow under straight hime-cut bangs across upper forehead
		float fringe = smoothstep(1.514, 1.560, face.y + 0.003 * cos(face.x * 110.0));
		col *= mix(vec3(1.0), vec3(0.90, 0.80, 0.86), fringe * 0.58);
		// Subtle warm rose-peach cheekbone blush
		vec2 blush = (face - vec2(0.044, 1.473)) / vec2(0.024, 0.011);
		col = mix(col, vec3(0.98, 0.48, 0.52), 0.14 * exp(-dot(blush, blush)));
		// Delicate nose-tip micro-shadow so nose reads cleanly on bright skin
		vec2 nose = (face - vec2(0.001, 1.472)) / vec2(0.0042, 0.0032);
		col *= mix(vec3(1.0), vec3(0.86, 0.66, 0.68), 0.46 * exp(-dot(nose, nose)));
		// Subtle warm coral-rose tint & sheen on her smug half-smile
		vec2 lip = (face - vec2(0.000, 1.4455)) / vec2(0.0145, 0.0042);
		col = mix(col, vec3(0.88, 0.34, 0.40), 0.22 * exp(-dot(lip, lip)));
		vec2 lip_glint = (v_rest_xy - vec2(-0.002, 1.4445)) / vec2(0.0055, 0.0016);
		emis += vec3(0.048, 0.036, 0.040) * exp(-dot(lip_glint, lip_glint));
	} else if (surface_kind == 9) {
		// Bare shoulders/arms/legs get warm porcelain peach so white ruffled bodice & socks separate crisply
		float bare = 1.0 - smoothstep(0.18, 0.55, overlay_a);
		col *= mix(vec3(1.0), vec3(1.00, 0.945, 0.925), bare);
	} else if (surface_kind == 2) {
		// Sclera curved upper-eyelid ambient occlusion (prevents flat white sticker eyes)
		float lid_ao = smoothstep(1.491, 1.505, v_rest_xy.y);
		col *= mix(vec3(1.0), vec3(0.68, 0.62, 0.78), lid_ao * 0.85);
	} else if (surface_kind == 3) {
		// 4-point-star violet iris: deepen upper-lid band for lustrous HSR jewel depth
		float lid_top = smoothstep(1.495, 1.506, v_rest_xy.y);
		col *= mix(vec3(1.08, 1.02, 1.08), vec3(0.48, 0.30, 0.62), lid_top * 0.76);
	} else if (surface_kind == 8) {
		// Pearlescent silver crown transitioning gently to cool icy-lavender toward lower tips
		float red_strand = smoothstep(0.14, 0.32, tex.r - max(tex.g, tex.b));
		float tip_grad = 1.0 - smoothstep(0.55, 1.48, v_rest_xy.y);
		vec3 cool_pearl = mix(vec3(0.985, 0.975, 1.0), vec3(0.90, 0.86, 0.98), tip_grad * 0.72);
		col *= mix(cool_pearl, vec3(1.04, 0.96, 0.98), red_strand);
	} else if (surface_kind == 10) {
		// Cool pearl tint on white silk ruffles & checkered cards + band-limited orthogonal silk twill
		float white_silk = smoothstep(0.66, 0.88, min(tex.r, min(tex.g, tex.b)));
		col *= mix(vec3(1.0), vec3(0.955, 0.962, 1.0), white_silk);
		float warp_w = thread_wave(phases.x, widths.x);
		float weft_w = thread_wave(phases.y, widths.y);
		float silk_mask = 1.0 - smoothstep(1.42, 1.56, v_rest_xy.y);
		col *= 1.0 + (0.018 * warp_w + 0.014 * weft_w) * silk_mask;
		NORMAL = fold_cloth_normal(safe_normalize(NORMAL), dp_dx, dp_dy, shift_dx, shift_dy);
		float drape_zone = smoothstep(0.16, 0.32, v_rest_xy.y) * (1.0 - smoothstep(1.08, 1.24, v_rest_xy.y));
		vec2 folds = fold_weights(curve) * drape_zone;
		col *= mix(vec3(1.0), vec3(0.78, 0.72, 0.86), folds.x * 0.44);
		col *= 1.0 + 0.072 * folds.y;
	}

	vec3 base_exp = col * albedo_exposure;
	vec3 shadow_tint = mix(vec3(1.0), get_hsr_shadow_tint(tex.rgb, overlay_a), shadow_depth);

	float floor_bounce = 1.0 - smoothstep(-0.80, 0.25, v_world_normal.y);
	vec3 bounce = (surface_kind == 0 || surface_kind == 9) ? vec3(0.032, 0.028, 0.044) : vec3(0.038, 0.044, 0.068);
	vec3 shadow_floor = base_exp * (shadow_tint + bounce * floor_bounce);

	if (surface_kind == 3) {
		float violet_glow = smoothstep(0.24, 0.76, max(col.r, col.b));
		float lower_jewel = 1.0 - smoothstep(1.488, 1.499, v_rest_xy.y);
		shadow_floor = col * albedo_exposure * 0.92;
		emis += col * vec3(0.38, 0.20, 0.56) * violet_glow * (0.28 + 0.36 * lower_jewel);
	} else if (surface_kind == 4) {
		shadow_floor = col * 1.12;
		emis += col * 0.28;
	} else if (surface_kind == 8) {
		float tip_mask = 1.0 - smoothstep(0.55, 1.25, v_rest_xy.y);
		vec2 cell = floor(v_uv * 112.0);
		float h_val = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
		vec2 f_uv = fract(v_uv * 112.0) - 0.5;
		float star = inv_smoothstep(0.02, 0.18, length(f_uv)) * step(0.985, h_val);
		float twinkle = 0.55 + 0.45 * sin(TIME * 3.4 + h_val * 40.0);
		emis += vec3(0.96, 0.86, 1.0) * star * detail * twinkle * tip_mask * 0.72;
	}

	float fw = clamp(flash_amount, 0.0, 1.0);
	ALBEDO = base_exp;
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = mix(shadow_floor + emis, flash_color, fw);
}

void light() {
	vec3 n_vs = safe_normalize(NORMAL);
	vec3 v_vs = safe_normalize(VIEW);
	vec3 l_vs = safe_normalize(LIGHT);
	float visibility = 1.0 - clamp(flash_amount, 0.0, 1.0);
	if (is_key_light(LIGHT_IS_DIRECTIONAL, l_vs, v_main_l_vs)) {
		vec3 diff_f;
		vec3 spec_add;
		float real_shadow = smoothstep(0.18, 0.72, ATTENUATION);
		eval_aha_light_vs(v_uv, n_vs, v_vs, l_vs, real_shadow, v_response, v_material, v_live_hair_up, diff_f, spec_add);
		SPECULAR_LIGHT += key_radiance(ALBEDO, diff_f, spec_add, LIGHT_COLOR) * visibility;
	} else {
		float guard = (surface_kind <= 4 || surface_kind == 9) ? 0.30 : 0.85;
		vec3 fill = fill_response(n_vs, v_vs, l_vs, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT = add_fill(DIFFUSE_LIGHT, fill, guard * visibility);
	}
}
