shader_type spatial;
// Universal Forward+ HoYoverse PBR-NPR Cel Shader for Official Honkai: Star Rail & Genshin Impact Models
// Pure view-space Forward+ light() with real 4096/8192 shadow reception, calibrated Face SDF +
// warm porcelain peach SSS, curved upper-lid eye occlusion + jewel iris luminescence,
// Kajiya-Kay anisotropic Hair Angel-Ring, MatCap metalwork, live curvature cloth folds,
// thin-silk backlit transmission, and GPU garment fit.
render_mode cull_disabled, ambient_light_disabled;

// Surface kind:
//  0 = Face        1 = Eyelash/Brow  2 = EyeSclera   3 = EyeIris
//  4 = EyeHighlight                  7 = Mouth       8 = Hair
//  9 = Skin       10 = Outfit / Coat / Accessories
uniform int surface_kind = 10;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D face_sdf_tex : filter_linear, repeat_disable;
uniform bool use_face_sdf = false;
uniform sampler2D metal_map : source_color, filter_linear, repeat_enable;

uniform bool use_alpha_scissor = false;
uniform float alpha_cutoff = 0.42;

uniform float albedo_exposure = 0.74;
uniform float chroma_boost = 1.14;
uniform float shadow_depth = 0.94;
uniform float face_u_center = 0.50;
uniform float face_sdf_offset = 0.035;
uniform float face_sdf_softness = 0.030;
uniform float eye_y_center = 1.46;
uniform vec3 hair_shadow_tint = vec3(0.58, 0.55, 0.78);
uniform vec3 outfit_shadow_tint = vec3(0.56, 0.54, 0.74);
uniform vec3 face_direction = vec3(0.0, 0.0, 1.0);
uniform float hair_ring_intensity = 0.34;
uniform float metal_intensity = 0.70;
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

vec3 get_shadow_tint(vec3 raw_rgb) {
	if (surface_kind == 0 || surface_kind == 9) {
		return vec3(0.80, 0.66, 0.72);
	}
	if (surface_kind == 8) {
		return hair_shadow_tint;
	}
	if (surface_kind == 2) {
		return vec3(0.82, 0.78, 0.90);
	}
	if (surface_kind == 7) {
		return vec3(0.74, 0.56, 0.64);
	}
	float white_silk = smoothstep(0.64, 0.86, min(raw_rgb.r, min(raw_rgb.g, raw_rgb.b)));
	vec3 white_sh = vec3(0.66, 0.65, 0.80);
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
	float boot_gloss = (1.0 - smoothstep(0.15, 0.24, v_rest_xy.y)) * 0.42;
	return clamp(max(max(gold_metal * 0.86, silver_metal * 0.58), boot_gloss), 0.0, 0.88);
}

void eval_official_light_vs(
	vec2 uv,
	vec3 normal_vs,
	vec3 view_vs,
	vec3 l_vs,
	float real_shadow,
	vec2 response,
	vec4 material_sample,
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
		float eye_glint = smoothstep(0.84, 0.96, max(dot(normal_vs, h), 0.0)) * real_shadow * 0.26;
		out_diff_factor = vec3(0.18) * mix(0.60, 1.0, real_shadow);
		out_spec_add = vec3(1.0, 0.96, 1.0) * eye_glint;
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

			float u_sym = clamp(0.5 + (uv.x - face_u_center), 0.01, 0.99);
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
		vec3 sss_tint = (surface_kind == 0 || surface_kind == 9)
			? vec3(0.20, 0.068, 0.060)
			: (surface_kind == 8 ? vec3(0.11, 0.085, 0.18) : vec3(0.12, 0.075, 0.14));
		out_diff_factor = max(ramp_col - shadow_col, vec3(0.0)) + sss_tint * sss_band * mix(0.35, 1.0, real_shadow);

		out_spec_add = vec3(0.0);
		vec3 h = safe_normalize(l_flat_vs + view_vs);
		float ndoth = clamp(dot(normal_vs, h), 0.0, 1.0);
		float ndotv = max(dot(normal_vs, view_vs), 0.0);

		if (surface_kind == 8) {
			float strand_wave = 0.032 * sin(uv.x * 84.0 + uv.y * 12.0) + 0.016 * sin(uv.x * 168.0);
			vec3 head_up = safe_normalize(v_hair_up);
			float band = hair_band(normal_vs, head_up, l_flat_vs, view_vs, strand_wave, 0.21, response.y);
			float ring_vis = smoothstep(-0.22, 0.45, dot(normal_vs, l_flat_vs)) * smoothstep(0.14, 0.50, ndotv);
			vec3 ring_col = mix(vec3(1.0, 0.98, 1.0), raw_rgb + vec3(0.28), 0.30);
			out_spec_add += ring_col * band * ring_vis * hair_ring_intensity * albedo_exposure;
		} else if (surface_kind == 10) {
			float m_mask = eval_metal_mask(raw_rgb);
			if (m_mask > 0.02) {
				vec2 matcap_uv = 0.5 * normal_vs.xy + 0.5;
				matcap_uv.y = 1.0 - matcap_uv.y;
				vec3 mc = textureLod(metal_map, matcap_uv, 0.0).rgb;
				float spec_p = pow(ndoth, mix(20.0, 44.0, m_mask));
				vec3 raw_spec = (mc * 0.52 + vec3(spec_p * 0.90)) * m_mask * metal_intensity * (raw_rgb * 0.52 + vec3(0.48));
				float pk = max(raw_spec.r, max(raw_spec.g, raw_spec.b));
				out_spec_add += raw_spec * (0.36 / (0.36 + pk + 1e-4)) * albedo_exposure;
			}
			float cloth_zone = smoothstep(0.10, 0.28, v_rest_xy.y) * (1.0 - smoothstep(1.22, 1.42, v_rest_xy.y)) * (1.0 - m_mask);
			float back_view = pow(clamp(dot(-l_flat_vs, view_vs), 0.0, 1.0), 2.6);
			float back_side = smoothstep(-0.45, 0.35, -dot(normal_vs, l_flat_vs));
			float edge_trans = 0.35 + 0.65 * pow(clamp(1.0 - ndotv, 0.0, 1.0), 1.8);
			vec3 trans_tint = mix(raw_rgb * 1.18 + vec3(0.12), vec3(1.0, 0.96, 0.98), 0.28);
			out_spec_add += trans_tint * satin_lobe(ndoth, response.x, 18.0) * cloth_zone * 0.10;
			out_spec_add += trans_tint * back_view * back_side * edge_trans * cloth_zone * 0.18 * albedo_exposure;
		}
		out_spec_add *= mix(0.30, 1.0, real_shadow);
	}
}

void fragment() {
	vec3 dp_dx = dFdx(VERTEX);
	vec3 dp_dy = dFdy(VERTEX);
	vec3 shift_dx = dFdx(v_contact_shift);
	vec3 shift_dy = dFdy(v_contact_shift);
	float curve = cloth_curve(dp_dx, dp_dy, dFdx(v_smooth_n_vs), dFdy(v_smooth_n_vs), 0.045);
	vec2 phases = vec2(v_uv.x + v_uv.y * 0.35, v_uv.y - v_uv.x * 0.35) * 800.0;
	vec2 widths = fwidth(phases);
	float detail = inv_smoothstep(0.55, 2.8, length(fwidth(v_uv)) * 168.0);
	v_response = vec2(curve, detail);

	vec4 tex = texture(albedo_tex, v_uv);
	v_material = tex;
	if (use_alpha_scissor && tex.a < alpha_cutoff) {
		discard;
	}

	vec3 col = tex.rgb;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(vec3(0.0), mix(vec3(luma), col, chroma_boost));

	vec3 emis = vec3(0.0);

	if (surface_kind == 0) {
		col *= vec3(1.00, 0.96, 0.94);
		float dy = v_rest_xy.y - eye_y_center;
		// Delicate cool-rose shadow under bangs across upper forehead
		float fringe = smoothstep(0.018, 0.068, dy + 0.003 * cos(abs(v_rest_xy.x) * 110.0));
		col *= mix(vec3(1.0), vec3(0.91, 0.82, 0.87), fringe * 0.52);
		// Subtle warm peach cheekbone blush
		vec2 blush = (vec2(abs(v_rest_xy.x), dy) - vec2(0.042, -0.022)) / vec2(0.024, 0.011);
		col = mix(col, vec3(0.98, 0.48, 0.50), 0.12 * exp(-dot(blush, blush)));
	} else if (surface_kind == 9) {
		col *= vec3(1.00, 0.955, 0.935);
	} else if (surface_kind == 2) {
		float lid_ao = smoothstep(-0.004, 0.012, v_rest_xy.y - eye_y_center);
		col *= mix(vec3(1.0), vec3(0.70, 0.65, 0.80), lid_ao * 0.78);
	} else if (surface_kind == 3) {
		float lid_top = smoothstep(-0.002, 0.012, v_rest_xy.y - eye_y_center);
		col *= mix(vec3(1.06, 1.03, 1.06), vec3(0.56, 0.48, 0.66), lid_top * 0.62);
	} else if (surface_kind == 10) {
		float warp_w = thread_wave(phases.x, widths.x);
		float weft_w = thread_wave(phases.y, widths.y);
		float silk_mask = 1.0 - smoothstep(1.36, 1.52, v_rest_xy.y);
		col *= 1.0 + (0.014 * warp_w + 0.011 * weft_w) * silk_mask;
		NORMAL = fold_cloth_normal(safe_normalize(NORMAL), dp_dx, dp_dy, shift_dx, shift_dy);
		float drape_zone = smoothstep(0.14, 0.30, v_rest_xy.y) * (1.0 - smoothstep(1.12, 1.28, v_rest_xy.y));
		vec2 folds = fold_weights(curve) * drape_zone;
		col *= mix(vec3(1.0), vec3(0.84, 0.80, 0.90), folds.x * 0.32);
		col *= 1.0 + 0.048 * folds.y;
	}

	vec3 base_exp = col * albedo_exposure;
	vec3 shadow_tint = mix(vec3(1.0), get_shadow_tint(tex.rgb), shadow_depth);
	vec3 n_ws = safe_normalize(FRONT_FACING ? v_world_normal : -v_world_normal);
	float floor_bounce = 1.0 - smoothstep(-0.80, 0.25, n_ws.y);
	vec3 bounce = (surface_kind == 0 || surface_kind == 9) ? vec3(0.032, 0.028, 0.044) : vec3(0.038, 0.044, 0.068);
	vec3 shadow_floor = base_exp * (shadow_tint + bounce * floor_bounce);

	if (surface_kind == 3) {
		float lower_jewel = 1.0 - smoothstep(-0.012, 0.002, v_rest_xy.y - eye_y_center);
		shadow_floor = col * albedo_exposure * 0.90;
		emis += col * (0.14 + 0.24 * lower_jewel) * albedo_exposure;
	} else if (surface_kind == 4) {
		shadow_floor = col * 1.10;
		emis += col * 0.26;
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
		eval_official_light_vs(v_uv, n_vs, v_vs, l_vs, real_shadow, v_response, v_material, diff_f, spec_add);
		SPECULAR_LIGHT += key_radiance(ALBEDO, diff_f, spec_add, LIGHT_COLOR) * visibility;
	} else {
		float guard = (surface_kind <= 4 || surface_kind == 9) ? 0.30 : 0.85;
		vec3 fill = fill_response(n_vs, v_vs, l_vs, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT = add_fill(DIFFUSE_LIGHT, fill, guard * visibility);
	}
}
