shader_type spatial;
// Gen-3 Master Forward+ HoYoverse PBR-NPR Cel Shader for Official Honkai: Star Rail & Genshin Impact Models
// Pure view-space Forward+ light() with real 4096/8192 shadow reception, 3D-calibrated symmetric Face SDF +
// warm porcelain SSS & portrait shading (bangs fringe shadow, cheek blush, nose-tip micro-shadow, lip tint & glint),
// curved upper-lid eye occlusion + per-hero jewel iris luminescence & cornea glint,
// crown-to-tip hair color grading + Kajiya-Kay double Angel-Ring specular,
// MatCap metalwork, velvet/satin Fresnel sheen, selective elemental gem shimmer,
// live curvature cloth folds, thin-silk backlit transmission, and GPU garment fit.
render_mode cull_disabled, ambient_light_disabled;

// Surface kind:
//  0 = Face        1 = Eyelash/Brow  2 = EyeSclera   3 = EyeIris
//  4 = EyeHighlight                  7 = Mouth       8 = Hair
//  9 = Skin       10 = Outfit / Coat / Accessories
uniform int surface_kind = 10;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D face_sdf_tex : filter_linear, repeat_disable;
uniform bool use_face_sdf = false;
uniform sampler2D metal_map : source_color, filter_linear, repeat_enable;

uniform bool use_alpha_scissor = false;
uniform float alpha_cutoff = 0.42;
uniform int lining_mode = 0;
uniform bool tailored_coat = false;
uniform bool rose_iris = false;
uniform vec4 iris_bounds = vec4(0.037, 1.55, 0.011, 0.010); // rest center xy and radii

uniform float albedo_exposure = 0.74;
uniform float chroma_boost = 1.15;
uniform float shadow_depth = 0.94;
// Pose-invariant 3D face bounds: (half_width, min_y, max_y) for exact symmetric 3D Face SDF lookup
uniform vec3 face_bounds = vec3(0.084, 1.32, 1.52);
// Exact 3D facial landmarks: (eye_y, nose_y, mouth_y, blush_strength)
uniform vec4 face_landmarks = vec4(1.46, 1.435, 1.408, 0.13);
uniform float face_sdf_offset = 0.032;
uniform float face_sdf_softness = 0.028;
uniform vec3 skin_tint = vec3(1.00, 0.958, 0.938);
uniform vec3 blush_tint = vec3(0.98, 0.48, 0.50);
uniform vec3 lip_tint = vec3(0.88, 0.36, 0.42);
uniform vec3 eye_glow_tint = vec3(0.45, 0.65, 1.0);
uniform float eye_glow_strength = 0.42;

uniform vec3 hair_shadow_tint = vec3(0.58, 0.55, 0.78);
uniform vec3 hair_tip_tint = vec3(0.94, 0.92, 1.02);
uniform vec2 hair_grad_range = vec2(0.85, 1.52);
uniform vec3 hair_ring_tint = vec3(0.96, 0.95, 1.0);
uniform float hair_ring_intensity = 0.38;

uniform vec3 outfit_shadow_tint = vec3(0.56, 0.54, 0.74);
uniform vec3 fabric_sheen_tint = vec3(0.92, 0.88, 1.0);
uniform float fabric_sheen_strength = 0.15;
uniform vec3 accent_emissive_tint = vec3(0.45, 0.88, 1.0);
uniform float accent_emissive_strength = 0.0;
uniform float boot_gloss_y = 0.22;

uniform vec3 face_direction = vec3(0.0, 0.0, 1.0);
uniform float metal_intensity = 0.74;
uniform float flash_amount = 0.0;
uniform vec3 flash_color = vec3(1.38, 0.86, 0.36);

global uniform vec3 main_light_direction;

varying vec2 v_uv;
varying vec2 v_fabric; // cloth response, signed side of a paired lining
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
#include "avatar_detail.gdshaderinc"
varying vec2 v_response;
varying vec4 v_material;
varying vec3 v_live_hair_up;

#include "garment_fit.gdshaderinc"

void vertex() {
	v_hair_up = safe_normalize(mat3(MODELVIEW_MATRIX) * head_axis(outfit_lids, vec3(0.0, 1.0, 0.0)));
	vec3 fitted = fit_costume(VERTEX, CUSTOM1);
	v_contact_shift = mat3(MODELVIEW_MATRIX) * (fitted - VERTEX);
	VERTEX = fitted;
	float side = lining_mode == 1 ? -1.0 : (lining_mode == 2 ? COLOR.r - COLOR.g : 0.0);
	v_fabric = vec2(clamp(CUSTOM1.z, 0.0, 1.0), side);
	if (side != 0.0) {
		// Coplanar lining uses the exact same skin and collision projection.
		// Give the interior a sub-millimeter depth lead along its viewing ray.
		vec3 to_eye = safe_normalize(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		VERTEX += (transpose(mat3(MODELVIEW_MATRIX)) * to_eye) * 0.00035;
	}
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

vec3 get_shadow_tint(vec3 raw_rgb) {
	if (surface_kind == 0 || surface_kind == 9) {
		return vec3(0.80, 0.655, 0.71);
	}
	if (surface_kind == 8) {
		return hair_shadow_tint;
	}
	if (surface_kind == 2) {
		return vec3(0.81, 0.77, 0.90);
	}
	if (surface_kind == 7) {
		return vec3(0.73, 0.55, 0.63);
	}
	float white_silk = smoothstep(0.64, 0.86, min(raw_rgb.r, min(raw_rgb.g, raw_rgb.b)));
	vec3 white_sh = vec3(0.66, 0.645, 0.80);
	return mix(outfit_shadow_tint, white_sh, white_silk);
}

float eval_metal_mask(vec3 raw_rgb) {
	if (surface_kind != 10) {
		return 0.0;
	}
	float luma = dot(raw_rgb, vec3(0.299, 0.587, 0.114));
	float sat = (max(raw_rgb.r, max(raw_rgb.g, raw_rgb.b)) - min(raw_rgb.r, min(raw_rgb.g, raw_rgb.b))) / max(luma, 0.08);
	float gold_metal = smoothstep(0.14, 0.30, raw_rgb.r - raw_rgb.b) * smoothstep(0.32, 0.58, raw_rgb.g) * (1.0 - smoothstep(0.76, 0.92, raw_rgb.b));
	float silver_metal = (1.0 - smoothstep(0.10, 0.26, sat)) * smoothstep(0.34, 0.66, luma) * (1.0 - smoothstep(0.86, 0.96, luma));
	float boot_gloss = (1.0 - smoothstep(boot_gloss_y - 0.06, boot_gloss_y + 0.03, v_rest_xy.y)) * 0.48;
	return clamp(max(max(gold_metal * 0.88, silver_metal * 0.62), boot_gloss), 0.0, 0.90);
}

void eval_official_light_vs(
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
	vec3 raw_rgb = material_sample.rgb;
	vec3 shadow_col = mix(vec3(1.0), get_shadow_tint(raw_rgb), shadow_depth);
	vec3 warm_key = (surface_kind == 0 || surface_kind == 9)
		? vec3(1.01, 0.99, 0.975)
		: vec3(1.03, 1.01, 0.99);

	if (surface_kind == 4) {
		out_diff_factor = vec3(0.06);
		out_spec_add = vec3(0.0);
	} else if (surface_kind == 3) {
		vec3 h = safe_normalize(l_vs + view_vs);
		float ndoth = max(dot(normal_vs, h), 0.0);
		float eye_glint = smoothstep(0.976, 0.998, ndoth) * real_shadow * 0.095;
		float cornea_sheen = pow(ndoth, 38.0) * real_shadow * 0.038;
		out_diff_factor = vec3(0.18) * mix(0.62, 1.0, real_shadow);
		out_spec_add = vec3(1.0, 0.97, 1.0) * eye_glint + mix(vec3(1.0), eye_glow_tint, 0.45) * cornea_sheen;
	} else if (surface_kind == 1 || surface_kind == 2 || surface_kind == 7) {
		float ndotl = dot(normal_vs, l_vs);
		float lit = smoothstep(-0.26, 0.34, ndotl) * mix(0.60, 1.0, real_shadow);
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

			// Exact symmetric 3D-space Face SDF coordinates (zero UV-seam skew, exact nose center!)
			vec2 sdf_uv = vec2(
				clamp(0.5 + v_rest_xy.x / max(face_bounds.x * 2.0, 0.02), 0.01, 0.99),
				clamp(1.0 - (v_rest_xy.y - face_bounds.y) / max(face_bounds.z - face_bounds.y, 0.02), 0.01, 0.99)
			);
			float sdf_val = face_field(face_sdf_tex, sdf_uv, fcrossl);
			float softness = max(face_sdf_softness, 0.001);
			float thr = -0.5 * fdotl + 0.5 + face_sdf_offset;
			float sdf_lit = smoothstep(thr - softness, thr + softness, sdf_val);
			float safe_cast = mix(real_shadow, 1.0, 0.46);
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
		vec3 sss_tint = (surface_kind == 0 || surface_kind == 9)
			? vec3(0.21, 0.070, 0.062)
			: (surface_kind == 8 ? vec3(0.11, 0.085, 0.19) : vec3(0.125, 0.075, 0.14));
		out_diff_factor = max(ramp_col - shadow_col, vec3(0.0)) + sss_tint * sss_band * mix(0.35, 1.0, real_shadow);

		out_spec_add = vec3(0.0);
		vec3 h = safe_normalize(l_flat_vs + view_vs);
		float ndoth = clamp(dot(normal_vs, h), 0.0, 1.0);
		float ndotv = max(dot(normal_vs, view_vs), 0.0);

		if (surface_kind == 8) {
			// Next-gen strand-following Kajiya-Kay dual Angel-Ring + chromatic scatter + sunlit backlit silk halo!
			float strand_wave = 0.024 * material_sample.a + 0.036 * sin(uv.x * 84.0 + uv.y * 12.0) + 0.020 * sin(uv.x * 168.0 - uv.y * 22.0) + 0.010 * sin(uv.x * 310.0);
			vec3 hair_flow = safe_normalize(hair_up_vs);
			float band = hair_band(normal_vs, hair_flow, l_flat_vs, view_vs, strand_wave, 0.21, response.y);
			float ring_vis = smoothstep(-0.22, 0.45, dot(normal_vs, l_flat_vs)) * smoothstep(0.12, 0.48, ndotv);
			vec3 ring_col = mix(hair_ring_tint, raw_rgb + vec3(0.28), 0.30);
			out_spec_add += ring_col * band * ring_vis * (hair_ring_intensity * 1.18) * albedo_exposure;
			float tip_m = 1.0 - smoothstep(hair_grad_range.x, hair_grad_range.y, v_rest_xy.y);
			float b_rim = hair_backlit_rim(normal_vs, view_vs, l_flat_vs, tip_m);
			vec3 rim_col = mix(raw_rgb * 1.24 + vec3(0.18), hair_ring_tint, 0.42);
			out_spec_add += rim_col * b_rim * 0.26 * albedo_exposure;
		} else if (surface_kind == 10) {
			float m_mask = eval_metal_mask(raw_rgb);
			if (m_mask > 0.02) {
				vec2 matcap_uv = 0.5 * normal_vs.xy + 0.5;
				matcap_uv.y = 1.0 - matcap_uv.y;
				vec3 mc = textureLod(metal_map, matcap_uv, 0.0).rgb;
				float spec_p = pow(ndoth, mix(20.0, 48.0, m_mask));
				vec3 raw_spec = (mc * 0.54 + vec3(spec_p * 0.94)) * m_mask * metal_intensity * (raw_rgb * 0.50 + vec3(0.50));
				float pk = max(raw_spec.r, max(raw_spec.g, raw_spec.b));
				out_spec_add += raw_spec * (0.38 / (0.38 + pk + 1e-4)) * albedo_exposure;
			}
			float cloth_zone = smoothstep(0.08, 0.26, v_rest_xy.y) * (1.0 - smoothstep(1.36, 1.54, v_rest_xy.y)) * (1.0 - m_mask);
			float sheen = velvet_sheen(ndotv, dot(normal_vs, l_flat_vs), response.x);
			out_spec_add += fabric_sheen_tint * sheen * (fabric_sheen_strength * 1.38) * cloth_zone * albedo_exposure;
			float back_view = pow(clamp(dot(-l_flat_vs, view_vs), 0.0, 1.0), 2.4);
			float back_side = smoothstep(-0.45, 0.35, -dot(normal_vs, l_flat_vs));
			float edge_trans = 0.36 + 0.64 * pow(clamp(1.0 - ndotv, 0.0, 1.0), 1.7);
			vec3 trans_tint = mix(raw_rgb * 1.22 + vec3(0.12), fabric_sheen_tint, 0.36);
			out_spec_add += trans_tint * satin_lobe(ndoth, response.x, 18.0) * cloth_zone * 0.145;
			out_spec_add += trans_tint * back_view * back_side * edge_trans * cloth_zone * 0.28 * albedo_exposure;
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
	vec2 warp_dx = dFdx(phases);
	vec2 warp_dy = dFdy(phases);
	vec2 uv_width = fwidth(v_uv);
	float detail = inv_smoothstep(0.55, 2.8, length(fwidth(v_uv)) * 168.0);
	v_response = vec2(curve, detail);
	vec3 head_up = safe_normalize(v_hair_up);
	vec3 flow = live_hair_up(dp_dx * 1000.0, dp_dy * 1000.0, v_rest_xy.y * 1000.0, head_up);
	float loose = 1.0 - smoothstep(hair_grad_range.x, hair_grad_range.y, v_rest_xy.y);
	v_live_hair_up = safe_normalize(mix(head_up, flow, loose * v_fabric.x * 0.55));

	vec4 tex = texture(albedo_tex, v_uv);
	tex.rgb = portrait_color(albedo_tex, v_uv, tex.rgb);
	v_material = tex;
	if (v_fabric.y * (FRONT_FACING ? 1.0 : -1.0) < 0.0) discard;
	if (use_alpha_scissor && tex.a < alpha_cutoff) {
		discard;
	}

	vec3 col = tex.rgb;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(vec3(0.0), mix(vec3(luma), col, chroma_boost));

	vec3 emis = vec3(0.0);
	float eye_y = face_landmarks.x;
	float nose_y = face_landmarks.y;
	float mouth_y = face_landmarks.z;
	float blush_str = face_landmarks.w;

	if (surface_kind == 0) {
		// Authentic HoYoverse close-up portrait face calibration (pose-invariant via v_rest_xy!)
		col *= skin_tint;
		vec2 face = vec2(abs(v_rest_xy.x), v_rest_xy.y);
		float dy_eye = face.y - eye_y;
		// Delicate cool-rose cast shadow under bangs across upper forehead
		float fringe = smoothstep(0.020, 0.070, dy_eye + 0.003 * cos(face.x * 112.0));
		col *= mix(vec3(1.0), vec3(0.90, 0.80, 0.86), fringe * 0.56);
		// Subtle warm cheekbone blush positioned relative to hero's exact eye_y
		vec2 blush = (vec2(face.x, dy_eye) - vec2(0.042, -0.022)) / vec2(0.024, 0.011);
		col = mix(col, blush_tint, blush_str * exp(-dot(blush, blush)));
		// Sculpted nose-tip micro-shadow so nose reads crisply under bright daylight
		vec2 nose = (face - vec2(0.001, nose_y)) / vec2(0.0044, 0.0034);
		col *= mix(vec3(1.0), vec3(0.86, 0.67, 0.69), 0.44 * exp(-dot(nose, nose)));
		// Delicate lip tint + glossy lower-lip micro-glint
		vec2 lip = (face - vec2(0.000, mouth_y)) / vec2(0.0135, 0.0040);
		col = mix(col, lip_tint, 0.21 * exp(-dot(lip, lip)));
		vec2 lip_glint = (v_rest_xy - vec2(-0.002, mouth_y - 0.001)) / vec2(0.0052, 0.0016);
		emis += vec3(0.044, 0.034, 0.038) * exp(-dot(lip_glint, lip_glint));
	} else if (surface_kind == 9) {
		col *= skin_tint * vec3(1.00, 0.995, 0.995);
	} else if (surface_kind == 2) {
		// Sclera curved upper-eyelid ambient occlusion (prevents flat white sticker eyes)
		float eye_arch = 0.004 * (1.0 - smoothstep(0.0, 0.045, abs(abs(v_rest_xy.x) - 0.032)));
		float lid_ao = smoothstep(-0.003, 0.012, (v_rest_xy.y - eye_y) + eye_arch);
		col *= mix(vec3(1.0), vec3(0.68, 0.63, 0.79), lid_ao * 0.84);
	} else if (surface_kind == 3) {
		// Jewel iris depth: darken upper-lid crescent, brighten lower caustic ring
		vec2 iris = (vec2(abs(v_rest_xy.x), v_rest_xy.y) - iris_bounds.xy) / iris_bounds.zw;
		float r = length(iris);
		float limbal = smoothstep(0.67, 1.03, r);
		float lid_top = smoothstep(-0.45, 0.84, iris.y);
		float pigment = 1.0 - 0.49 * limbal - 0.20 * (1.0 - smoothstep(0.10, 0.44, r));
		col *= mix(vec3(1.03, 1.00, 1.04), vec3(0.38, 0.31, 0.49), lid_top) * pigment;
		// Kafka's base atlas is a flat rose gradient. Retain the separate
		// painted catchlight UV island while deepening the iris and rim.
		if (rose_iris && v_uv.y > 0.72) {
			float pupil = 1.0 - smoothstep(0.20, 0.36, length(iris * vec2(1.10, 0.92)));
			float ring = exp(-npr_sq((r - 0.42) * 11.0));
			vec3 rose = col * mix(vec3(0.62, 0.36, 0.59), vec3(0.19, 0.09, 0.24), lid_top);
			col = mix(rose * (1.0 - 0.54 * limbal), vec3(0.058, 0.008, 0.044), pupil);
			emis += ring * vec3(0.055, 0.010, 0.035);
		}
		float lower_arc = exp(-npr_sq((r - 0.63) * 8.0)) * inv_smoothstep(-0.35, 0.12, iris.y);
		emis += eye_glow_tint * lower_arc * 0.080 * detail;
	} else if (surface_kind == 8) {
		float fibre = strand_fibres(v_uv, uv_width);
		v_material.a = fibre;
		col *= 1.0 + fibre * (0.048 + loose * 0.025);
		float tip_grad = 1.0 - smoothstep(hair_grad_range.x, hair_grad_range.y, v_rest_xy.y);
		col *= mix(vec3(1.0), hair_tip_tint, tip_grad * 0.72);
	} else if (surface_kind == 10) {
		// Cool pearl tone protection on white silk + band-limited orthogonal weave & live cloth fold shading
		float white_silk = smoothstep(0.66, 0.88, min(tex.r, min(tex.g, tex.b)));
		col *= mix(vec3(1.0), vec3(0.958, 0.964, 1.0), white_silk);
		float silk_mask = (1.0 - smoothstep(1.38, 1.54, v_rest_xy.y)) * (1.0 - eval_metal_mask(tex.rgb));
		float drape = max(v_fabric.x, tailored_coat || lining_mode != 0 ? 1.0 : 0.0);
		vec2 yarn = vec2(thread_wave(phases.x, widths.x), thread_wave(phases.y, widths.y));
		vec2 fine = vec2(thread_wave(phases.x * 2.6, widths.x * 2.6), thread_wave(phases.y * 2.6, widths.y * 2.6));
		float nap = tailored_coat ? 1.0 : (lining_mode != 0 ? 0.45 : 0.72);
		vec2 weave = yarn + fine * nap * 0.63;
		col *= 1.0 + dot(weave, vec2(0.025, 0.018)) * silk_mask * mix(0.65, 1.0, drape);
		NORMAL = fold_cloth_normal(safe_normalize(NORMAL), dp_dx, dp_dy, shift_dx, shift_dy);
		NORMAL = woven_normal(NORMAL, dp_dx, dp_dy, warp_dx, warp_dy, weave, 0.061 * silk_mask * nap * drape);
		float drape_zone = smoothstep(0.12, 0.28, v_rest_xy.y) * (1.0 - smoothstep(1.22, 1.38, v_rest_xy.y));
		vec2 folds = fold_weights(FRONT_FACING ? curve : -curve) * drape_zone;
		folds *= mix(1.0, 1.48, drape);
		col *= mix(vec3(1.0), vec3(0.78, 0.73, 0.86), folds.x * 0.44);
		col *= 1.0 + 0.072 * folds.y;
		// Selective elemental gem / luminous trim shimmer (strictly gated to high-chroma accent pixels)
		if (accent_emissive_strength > 0.001) {
			float c_max = max(tex.r, max(tex.g, tex.b));
			float c_min = min(tex.r, min(tex.g, tex.b));
			float chroma_v = c_max - c_min;
			vec3 n_accent = safe_normalize(accent_emissive_tint);
			vec3 n_tex = safe_normalize(tex.rgb + vec3(0.001));
			float hue_match = smoothstep(0.86, 0.97, dot(n_tex, n_accent));
			float gem_gate = smoothstep(0.28, 0.56, chroma_v) * smoothstep(0.36, 0.72, c_max) * hue_match;
			emis += col * accent_emissive_tint * gem_gate * accent_emissive_strength * albedo_exposure;
		}
	}

	vec3 base_exp = col * albedo_exposure;
	vec3 shadow_tint = mix(vec3(1.0), get_shadow_tint(tex.rgb), shadow_depth);
	vec3 n_ws = safe_normalize(FRONT_FACING ? v_world_normal : -v_world_normal);
	float floor_bounce = 1.0 - smoothstep(-0.80, 0.25, n_ws.y);
	vec3 bounce = (surface_kind == 0 || surface_kind == 9) ? vec3(0.032, 0.028, 0.044) : vec3(0.038, 0.044, 0.068);
	vec3 shadow_floor = base_exp * (shadow_tint + bounce * floor_bounce);

	if (surface_kind == 3) {
		float lower_jewel = 1.0 - smoothstep(-0.011, 0.003, v_rest_xy.y - iris_bounds.y);
		float jewel_sat = smoothstep(0.14, 0.55, max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b)));
		shadow_floor = col * albedo_exposure * 0.92;
		emis += (col * 0.16 + col * eye_glow_tint * eye_glow_strength * (0.28 + 0.72 * lower_jewel) * (0.45 + 0.55 * jewel_sat)) * albedo_exposure;
	} else if (surface_kind == 4) {
		shadow_floor = col * 1.12;
		emis += col * 0.28;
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
		eval_official_light_vs(v_uv, n_vs, v_vs, l_vs, real_shadow, v_response, v_material, v_live_hair_up, diff_f, spec_add);
		SPECULAR_LIGHT += key_radiance(ALBEDO, diff_f, spec_add, LIGHT_COLOR) * visibility;
	} else {
		float guard = (surface_kind <= 4 || surface_kind == 9) ? 0.30 : 0.85;
		vec3 fill = fill_response(n_vs, v_vs, l_vs, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT = add_fill(DIFFUSE_LIGHT, fill, guard * visibility);
	}
}
