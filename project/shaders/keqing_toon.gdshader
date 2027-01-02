shader_type spatial;
// Gen-3 Authentic HoYoverse (HSR / ZZZ / Genshin) Forward+ Cel Shader for Keqing & Atelier Cast
// Features: 1024x1024 Calibrated Face SDF + Real 4096 Bangs-on-Forehead Cast Shadow Reception,
// Peach-Coral Subsurface Terminator Glow, Parallax Cornea Jewel Eyes with Curved Eyelid AO &
// Dual Floating Catchlights, Individualized Per-Character Gloves/Boots, Hair Angel-Ring,
// Gold MatCap, Stockings Knit, and Pure View-Space Forward+ light() Pipeline.
render_mode cull_disabled, ambient_light_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ilm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_map : source_color, filter_linear, repeat_enable;
uniform bool use_ilm = false;
uniform bool use_alpha_scissor = false;
uniform float alpha_cutoff = 0.42;

// Calibrated 1024x1024 Linear Grayscale Face SDF (mapped to Keqing Surf 0 & 1 UVs)
uniform sampler2D face_sdf_tex : filter_linear, repeat_disable;
uniform bool use_face_sdf = false;
uniform float face_sdf_offset = 0.045;
uniform float face_sdf_softness = 0.026;

// 0=face_skin, 1=eye_sclera, 2=eye_iris, 3=eye_line, 4=hair, 5=twintail,
// 6=dress_silk, 7=vision_frame, 8=vision_gem, 9=ribbon, 10=stockings, 11=cloak, 12=body_skin, 13=skirt
uniform bool player_skin = false;
uniform int part_type = 0;
uniform int wardrobe = -1;
uniform vec4 iris_tint : source_color = vec4(0.0);
uniform float albedo_exposure = 0.78;
uniform float chroma_boost = 1.15;
uniform float flash_amount = 0.0;
uniform vec3 flash_color = vec3(1.42, 0.88, 0.36);

// pose  = (breath, signed_stride, head_yaw, head_tilt)
// pose2 = (anim_time, flinch, crit_kick, strafe_vel)
uniform vec4 pose = vec4(0.0);
uniform vec4 pose2 = vec4(0.0);

global uniform vec3 main_light_direction;

varying vec3 v_world_normal;
varying vec3 v_smooth_n_vs;
varying vec3 v_local_pos;
varying vec2 v_uv;
varying vec3 v_head_fwd_vs;
varying vec3 v_head_left_vs;
varying vec3 v_head_up_vs;
varying vec3 v_main_l_vs;

#include "npr_math.gdshaderinc"
#include "cloth_shading.gdshaderinc"
#include "npr_lighting.gdshaderinc"
varying vec2 v_response;
varying vec4 v_material;
varying vec3 v_live_hair_up;
varying vec3 v_contact_shift;
#include "keqing_pose.gdshaderinc"
#include "garment_fit.gdshaderinc"
#include "face_acting.gdshaderinc"
#include "avatar_detail.gdshaderinc"
#include "keqing_detail.gdshaderinc"

void vertex() {
	vec3 fitted = fit_costume(VERTEX, CUSTOM1);
	v_contact_shift = mat3(MODELVIEW_MATRIX) * (fitted - VERTEX);
	VERTEX = fitted;
	if (player_skin && part_type < 4) VERTEX = shape_face(VERTEX, UV2);
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (!player_skin) { apply_keqing_pose(p, n); }
	VERTEX = p;
	NORMAL = safe_normalize(n);
	v_world_normal = safe_normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_smooth_n_vs = safe_normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_local_pos = p;
	v_uv = UV;

	// Compute exact view-space head basis (+Z forward, +X character left = U > 0.5, +Y head up)
	// and view-space global sun direction once per vertex so void light() needs ZERO matrix built-ins!
	vec3 hf = vec3(0.0, 0.0, 1.0);
	vec3 hl = vec3(1.0, 0.0, 0.0);
	vec3 hu = vec3(0.0, 1.0, 0.0);
	if (player_skin) {
		if (dot(outfit_lids, outfit_lids) > 0.1) {
			hf = head_axis(outfit_lids, hf);
			hl = head_axis(outfit_lids, hl);
			hu = head_axis(outfit_lids, hu);
		}
	} else {
		mat2 r_yaw = turn2(-pose.z);
		mat2 r_tilt = turn2(pose.w);
		mat2 r_pitch = turn2(-pose2.z * 0.24);
		hf.yz = r_pitch * hf.yz; hf.xz = r_yaw * hf.xz; hf.xy = r_tilt * hf.xy;
		hl.yz = r_pitch * hl.yz; hl.xz = r_yaw * hl.xz; hl.xy = r_tilt * hl.xy;
		hu.yz = r_pitch * hu.yz; hu.xz = r_yaw * hu.xz; hu.xy = r_tilt * hu.xy;
	}
	v_head_fwd_vs = safe_normalize((MODELVIEW_MATRIX * vec4(hf, 0.0)).xyz);
	v_head_left_vs = safe_normalize((MODELVIEW_MATRIX * vec4(hl, 0.0)).xyz);
	v_head_up_vs = safe_normalize((MODELVIEW_MATRIX * vec4(hu, 0.0)).xyz);
	v_main_l_vs = safe_normalize((VIEW_MATRIX * vec4(main_light_direction, 0.0)).xyz);
}

// Individualized bespoke Atelier leather/cuff/buckle recoloring for Gloves & Shoes (part_type == 6, wardrobe >= 0)
vec3 recolor_atelier_leather(vec3 raw_rgb, float ilm_metal, vec2 uv, vec2 rest_uv) {
	float warm_gold = smoothstep(0.08, 0.22, raw_rgb.r - raw_rgb.b) * smoothstep(0.22, 0.45, raw_rgb.g);
	float is_buckle = clamp(smoothstep(0.16, 0.42, ilm_metal) + warm_gold * 0.85, 0.0, 1.0);

	float raw_luma = dot(raw_rgb, vec3(0.28, 0.42, 0.30));
	float grain = clamp(0.46 + raw_luma * 2.35, 0.48, 1.24);

	bool is_shoe = (rest_uv.y < 0.32) || (uv.y < 0.43 && uv.x < 0.145);
	float cuff_mask = is_shoe
		? smoothstep(0.36, 0.415, uv.y)
		: smoothstep(0.585, 0.648, uv.y);
	float piping_band = is_shoe
		? (1.0 - smoothstep(0.006, 0.018, abs(uv.y - 0.382)))
		: (1.0 - smoothstep(0.006, 0.017, abs(uv.y - 0.598)));
	float finger_tip = is_shoe ? 0.0 : inv_smoothstep(0.455, 0.525, uv.y);

	vec3 main_col = vec3(0.18, 0.18, 0.22);
	vec3 cuff_col = vec3(0.86, 0.88, 0.92);
	vec3 trim_col = vec3(0.92, 0.72, 0.30);
	vec3 buckle_col = raw_rgb * vec3(1.08, 1.02, 0.92);

	if (wardrobe == 0) {
		// Lanxi (澜汐): Pearl-white silk-leather gloves + seafoam-teal cuff & aqua piping; deep ocean-teal heels
		main_col = is_shoe ? vec3(0.055, 0.22, 0.32) : vec3(0.84, 0.90, 0.93);
		cuff_col = is_shoe ? vec3(0.12, 0.54, 0.60) : vec3(0.11, 0.58, 0.64);
		trim_col = vec3(0.88, 0.78, 0.52);
		buckle_col = mix(raw_rgb, vec3(0.92, 0.82, 0.56) * clamp(raw_luma * 2.0, 0.4, 1.3), 0.45);
	} else if (wardrobe == 1) {
		// Feijin (绯烬): Sleek obsidian-charcoal gloves + scarlet-crimson cuff + antique burnished gold trim
		main_col = is_shoe ? vec3(0.075, 0.068, 0.090) : vec3(0.095, 0.088, 0.115);
		cuff_col = vec3(0.68, 0.11, 0.12);
		trim_col = vec3(0.92, 0.68, 0.26);
		buckle_col = raw_rgb * vec3(1.14, 1.00, 0.76);
	} else if (wardrobe == 2) {
		// Yetang (夜棠): Midnight-navy silk gloves + starlight silver-lavender cuff & pale silver-gold clasps
		main_col = is_shoe ? vec3(0.075, 0.068, 0.19) : vec3(0.10, 0.09, 0.24);
		cuff_col = vec3(0.58, 0.56, 0.88);
		trim_col = vec3(0.84, 0.80, 0.96);
		buckle_col = mix(raw_rgb, vec3(0.84, 0.82, 0.96) * clamp(raw_luma * 2.1, 0.4, 1.3), 0.35);
	} else if (wardrobe == 3) {
		// Jifeng (霁锋): Tactical ivory-white back-of-hand + flight-navy fingers + aviation safety-orange cuff trim
		vec3 white_tac = vec3(0.88, 0.90, 0.94);
		vec3 navy_tac = vec3(0.085, 0.135, 0.245);
		main_col = is_shoe ? navy_tac : mix(white_tac, navy_tac, finger_tip * 0.92);
		cuff_col = is_shoe ? white_tac : vec3(0.10, 0.15, 0.27);
		trim_col = vec3(0.96, 0.26, 0.06);
		buckle_col = vec3(0.76, 0.80, 0.88) * clamp(0.45 + raw_luma * 1.9, 0.45, 1.25);
	} else if (wardrobe == 4) {
		// Qizou (绮奏): Concert emerald-jade leather + ivory-cream cuff + burnished brass-gold piping & buckles
		main_col = is_shoe ? vec3(0.045, 0.19, 0.17) : vec3(0.065, 0.35, 0.28);
		cuff_col = vec3(0.92, 0.89, 0.82);
		trim_col = vec3(0.92, 0.68, 0.26);
		buckle_col = raw_rgb * vec3(1.12, 1.02, 0.78);
	}

	vec3 dyed = mix(main_col, cuff_col, cuff_mask) * grain;
	dyed = mix(dyed, trim_col * (0.78 + 0.32 * grain), piping_band * 0.92);
	return mix(dyed, buckle_col, is_buckle);
}

// Shared shadow/lit/SSS tint profiles for Keqing & Atelier surfaces
void get_part_palettes(int ptype, out vec3 shadow_col, out vec3 lit_col, out vec3 sss_col) {
	if (ptype == 0) {
		shadow_col = vec3(0.83, 0.70, 0.76);
		lit_col = vec3(0.99, 0.965, 0.945);
		sss_col = vec3(0.19, 0.068, 0.054);
	} else if (ptype == 12) {
		shadow_col = vec3(0.81, 0.68, 0.75);
		lit_col = vec3(1.03, 1.00, 0.975);
		sss_col = vec3(0.17, 0.062, 0.052);
	} else if (ptype == 1) {
		shadow_col = vec3(0.84, 0.82, 0.91);
		lit_col = vec3(1.00, 0.99, 1.00);
		sss_col = vec3(0.0);
	} else if (ptype == 2) {
		shadow_col = vec3(0.88, 0.85, 0.94);
		lit_col = vec3(1.05, 1.03, 1.07);
		sss_col = vec3(0.0);
	} else if (ptype == 3) {
		shadow_col = vec3(0.84, 0.80, 0.89);
		lit_col = vec3(1.00, 0.99, 1.00);
		sss_col = vec3(0.0);
	} else if (ptype == 4 || ptype == 5) {
		shadow_col = vec3(0.58, 0.57, 0.84);
		lit_col = vec3(1.04, 1.015, 0.99);
		sss_col = vec3(0.15, 0.085, 0.21);
	} else if (ptype == 8) {
		shadow_col = vec3(0.88, 0.86, 0.95);
		lit_col = vec3(1.00, 0.98, 1.02);
		sss_col = vec3(0.0);
	} else if (ptype == 10) {
		shadow_col = vec3(0.56, 0.53, 0.70);
		lit_col = vec3(1.04, 1.015, 0.99);
		sss_col = vec3(0.12, 0.068, 0.16);
	} else {
		shadow_col = vec3(0.54, 0.56, 0.83);
		lit_col = vec3(1.045, 1.015, 0.985);
		sss_col = vec3(0.15, 0.082, 0.20);
	}
}

void fragment() {
	// First-order footprints before eye parallax, material masks or alpha rejection.
	vec3 dp_dx = dFdx(VERTEX);
	vec3 dp_dy = dFdy(VERTEX);
	vec3 shift_dx = dFdx(v_contact_shift);
	vec3 shift_dy = dFdy(v_contact_shift);
	float curve = cloth_curve(dp_dx, dp_dy, dFdx(v_smooth_n_vs), dFdy(v_smooth_n_vs), 0.048);
	float detail = inv_smoothstep(0.55, 2.8, length(fwidth(v_uv)) * 160.0);
	float u_abs = abs(UV2.x);
	float band_aa = max(0.0005, fwidth(UV2.y + 0.22 * abs(u_abs - 0.064)) * 0.65);
	float piping_aa = fwidth(u_abs);
	float knit_aa = 31.0 * piping_aa + 18.0 * fwidth(UV2.y);
	vec2 phases = vec2(v_uv.x + v_uv.y * 0.42, v_uv.y - v_uv.x * 0.42) * 760.0;
	vec2 widths = fwidth(phases);
	vec2 warp_dx = dFdx(phases);
	vec2 warp_dy = dFdy(phases);
	v_response = vec2(curve, detail);
	bool original = player_skin && wardrobe < 0;
	vec2 width_uv = fwidth(UV);
	vec3 head_up = safe_normalize(v_head_up_vs);
	v_live_hair_up = head_up;
	if (original && part_type == 5) {
		// Only loose locks bend away from head-up. Scale both derivatives to
		// millimeters and soften the triangle-local tangent near the roots.
		vec3 flow = live_hair_up(dp_dx * 1000.0, dp_dy * 1000.0, UV2.y * 1000.0, head_up);
		float loose = 1.0 - smoothstep(0.93, 1.39, UV2.y);
		v_live_hair_up = safe_normalize(mix(head_up, flow, 0.45 * loose));
	} else if (!original && (part_type == 4 || part_type == 5)) {
		v_live_hair_up = live_hair_up(dp_dx, dp_dy, UV2.y, head_up);
	}

	vec3 n_ws = safe_normalize(FRONT_FACING ? v_world_normal : -v_world_normal);
	vec3 view_vs = safe_normalize(-VERTEX);

	// 1. Sample albedo with Parallax Cornea Refraction on Eye Iris (part_type == 2)
	vec2 sample_uv = UV;
	if (part_type == 2) {
		vec2 view_tan = vec2(dot(view_vs, safe_normalize(v_head_left_vs)), dot(view_vs, safe_normalize(v_head_up_vs)));
		sample_uv = clamp(
			UV + vec2(-view_tan.x * 0.0034, view_tan.y * 0.0042),
			vec2(0.871, 0.006),
			vec2(0.994, 0.165)
		);
	}

	vec4 tex = texture(albedo_tex, sample_uv);
	vec4 ilm = use_ilm ? texture(ilm_tex, sample_uv) : vec4(0.0, 0.78, 0.25, 0.0);
	if (original) tex.rgb = portrait_color(albedo_tex, sample_uv, tex.rgb);
	v_material = ilm;
	if (use_alpha_scissor && tex.a < alpha_cutoff) {
		discard;
	}
	float ilm_metal = ilm.r;
	float ilm_emis = clamp((ilm.a - 0.063) / 0.937, 0.0, 1.0);

	vec3 albedo = tex.rgb;
	float luma = dot(albedo, vec3(0.2126, 0.7152, 0.0722));
	albedo = max(vec3(0.0), mix(vec3(luma), albedo, chroma_boost));

	// 2. Individualized Per-Character Gloves & Boots (part_type == 6, wardrobe >= 0)
	if (part_type == 6 && wardrobe >= 0) {
		albedo = recolor_atelier_leather(tex.rgb, ilm_metal, UV, UV2);
	}

	vec3 self_emis = vec3(0.0);

	// 3. Parallax Jewel Eyes: Curved Upper-Eyelid AO + Lower-Crescent Caustics + Dual Floating Catchlights
	if (original && (part_type == 4 || part_type == 5)) {
		albedo = lock_color(albedo, UV, width_uv, UV2.y, ilm_metal);
	}
	if (part_type == 1) {
		float eu = (abs(UV.x - 0.5) - 0.152) / 0.052;
		float lid_curve = 0.433 + 0.0045 * eu * eu;
		float lid_ao = 1.0 - smoothstep(0.413, lid_curve, UV.y);
		albedo *= mix(vec3(1.0, 0.99, 0.99), vec3(0.67, 0.61, 0.75), lid_ao * 0.88);
		if (iris_tint.a > 0.5) {
			albedo *= mix(vec3(1.0, 0.985, 0.985), vec3(0.76, 0.66, 0.74), smoothstep(1.351, 1.366, UV2.y) * 0.65);
		}
	} else if (part_type == 2) {
		if (iris_tint.a > 0.0) {
			float lum = max(albedo.r, albedo.b);
			albedo = mix(iris_tint.rgb * lum * 1.25 + albedo * 0.085, albedo, smoothstep(0.40, 0.72, albedo.g));
		}

		vec2 iris_p = vec2((sample_uv.x - 0.9348) / 0.059, (sample_uv.y - 0.0775) / 0.073);
		float r = length(iris_p);
		float ang = atan(iris_p.y, abs(iris_p.x) < 1e-8 ? 1e-8 : iris_p.x);

		float lid_top = inv_smoothstep(-0.78, -0.14, iris_p.y - 0.16 * iris_p.x * iris_p.x);
		float limbal = smoothstep(0.72, 0.96, r);
		float fibers = pow(abs(sin(14.0 * ang + r * 3.4)), 6.0) * smoothstep(0.26, 0.55, r) * (1.0 - smoothstep(0.76, 0.94, r));
		if (original) {
			// Attenuate radial spokes as their angular spacing falls below two pixels.
			float angular_width = length(width_uv / vec2(0.059, 0.073)) / max(r, 0.26);
			fibers *= 1.0 - smoothstep(0.04, 0.12, angular_width);
		}
		float lower_arc = smoothstep(0.06, 0.52, iris_p.y) * (1.0 - smoothstep(0.74, 0.96, r)) * smoothstep(0.28, 0.54, r);
		float inner_ring = (1.0 - smoothstep(0.02, 0.13, abs(r - 0.66))) * smoothstep(0.04, 0.42, iris_p.y);

		vec3 crown_tint = vec3(0.42, 0.34, 0.58);
		vec3 caustic_col = vec3(1.00, 0.54, 0.88);
		vec3 inner_glow = vec3(1.00, 0.82, 0.52);
		if (original) {
			caustic_col = vec3(0.68, 0.32, 0.78);
			inner_glow = vec3(0.95, 0.62, 0.66);
			albedo *= mix(vec3(1.0), vec3(0.62, 0.64, 0.78), lower_arc);
			albedo *= mix(vec3(1.0), vec3(0.74, 0.71, 0.86), limbal);
		}
		if (wardrobe == 0) {
			crown_tint = vec3(0.26, 0.46, 0.58);
			caustic_col = vec3(0.24, 0.98, 0.88);
			inner_glow = vec3(0.68, 1.00, 0.96);
		} else if (wardrobe == 1) {
			crown_tint = vec3(0.52, 0.24, 0.26);
			caustic_col = vec3(1.00, 0.62, 0.18);
			inner_glow = vec3(1.00, 0.88, 0.42);
		} else if (wardrobe == 2) {
			crown_tint = vec3(0.30, 0.30, 0.62);
			caustic_col = vec3(0.62, 0.68, 1.00);
			inner_glow = vec3(0.88, 0.74, 1.00);
		} else if (wardrobe == 3) {
			crown_tint = vec3(0.50, 0.36, 0.20);
			caustic_col = vec3(1.00, 0.74, 0.24);
			inner_glow = vec3(1.00, 0.92, 0.56);
		} else if (wardrobe == 4) {
			crown_tint = vec3(0.22, 0.46, 0.44);
			caustic_col = vec3(0.28, 0.96, 0.72);
			inner_glow = vec3(1.00, 0.74, 0.24);
		}

		albedo *= mix(vec3(1.08, 1.04, 1.06), crown_tint, lid_top * 0.76);
		albedo *= mix(vec3(1.0), vec3(0.36, 0.32, 0.44), limbal * 0.68);
		albedo += caustic_col * (fibers * 0.26 + inner_ring * 0.32);

		if (wardrobe == 4) {
			float amber_ring = (1.0 - smoothstep(0.02, 0.15, abs(r - 0.46))) * smoothstep(-0.22, 0.24, iris_p.y);
			albedo = mix(albedo, vec3(1.0, 0.70, 0.18), 0.72 * amber_ring);
		}

		self_emis += (caustic_col * 0.36 + inner_glow * 0.16) * (lower_arc * 0.85 + inner_ring * 0.45) * albedo_exposure;
		self_emis += albedo * vec3(0.95, 0.74, 1.0) * ilm_emis * 0.14;

		if (original) self_emis *= 0.70;

		// Dual floating glossy cornea catchlights (at un-shifted dome UV above recessed parallax iris!)
		vec2 cornea_p = vec2((UV.x - 0.9348) / 0.059, (UV.y - 0.0775) / 0.073);
		float twinkle = 0.92 + 0.08 * sin(TIME * 3.1 + pose2.x * 2.0);
		vec2 c1 = (cornea_p - vec2(-0.34, -0.34)) / vec2(0.22, 0.17);
		float oval_hi = 1.0 - smoothstep(0.55, 1.05, length(c1));
		vec2 c2 = abs(cornea_p - vec2(0.34, 0.36));
		float star_hi = 1.0 - smoothstep(0.06, 0.17, c2.x + c2.y * 0.85);
		vec2 c3 = abs(cornea_p - vec2(-0.28, 0.44));
		float micro_star = (1.0 - smoothstep(0.05, 0.13, c3.x + c3.y * 0.75)) * ((wardrobe == 4 || wardrobe == 2 || wardrobe == -1) ? 0.85 : 0.42);
		self_emis += vec3(0.98, 0.97, 1.0) * oval_hi * 0.52 * twinkle;
		self_emis += mix(vec3(1.0, 0.94, 0.86), inner_glow, 0.35) * (star_hi * 0.42 + micro_star * 0.34) * twinkle;
	} else if (part_type == 8) {
		float pulse = 0.90 + 0.16 * sin(pose2.x * 3.4 + TIME * 2.4);
		self_emis = (albedo * vec3(1.18, 0.72, 1.70) + vec3(0.30, 0.09, 0.56)) * 1.15 * pulse;
	} else if (ilm_emis > 0.05 && part_type >= 6) {
		float pulse = 0.90 + 0.16 * sin(pose2.x * 3.4 + TIME * 2.4);
		vec3 gem_tint = (part_type == 7) ? vec3(0.92, 0.48, 1.52) : vec3(0.96, 0.50, 1.40);
		self_emis += (albedo * gem_tint + vec3(0.15, 0.05, 0.28)) * ilm_emis * 1.08 * pulse;
	}

	// 4. Custom Atelier Surface Details (Face Makeup, Collar Skin Extension, Anti-Aliased Stockings)
	if (iris_tint.a > 0.5 || (original && part_type < 4)) {
		if (part_type == 0) {
			vec2 face = vec2(abs(UV2.x), UV2.y);
			vec2 blush = (face - vec2(0.054, 1.324)) / vec2(0.032, 0.012);
			float rose = exp(-dot(blush, blush));
			// Enhanced upper forehead fringe shadow gradient for crisp HoYoverse depth under bangs
			float fringe = smoothstep(1.362, 1.418, face.y + 0.004 * cos(face.x * 117.0));
			albedo *= mix(vec3(1.0), vec3(0.90, 0.77, 0.80), fringe * 0.68);
			// Soft warm peach cheek blush
			albedo = mix(albedo, vec3(0.98, 0.42, 0.40), (original ? 0.15 : 0.21) * rose);
			vec2 socket = (face - vec2(0.045, 1.364)) / vec2(0.027, 0.008);
			albedo *= mix(vec3(1.0), vec3(0.94, 0.75, 0.77), exp(-dot(socket, socket)) * 0.74);
			// Sculpted warm anime nose-tip wedge shadow + subtle calibrated bridge accent
			vec2 nose_tip = (face - vec2(0.0022, 1.3185)) / vec2(0.0052, 0.0034);
			float nose_wedge = exp(-dot(nose_tip, nose_tip));
			vec2 nose_side = (UV2 - vec2(-0.0032, 1.3215)) / vec2(0.0032, 0.0058);
			nose_wedge = clamp(nose_wedge + 0.55 * exp(-dot(nose_side, nose_side)), 0.0, 1.0);
			albedo *= mix(vec3(1.0), vec3(0.82, 0.58, 0.56), nose_wedge * (original ? 0.34 : 0.76));
			vec2 bridge = (face - vec2(0.001, 1.326)) / vec2(0.003, 0.005);
			self_emis += vec3(0.032, 0.026, 0.018) * exp(-dot(bridge, bridge));
			// Warm rose lip tint + subtle under-lip chin dimple shadow + gentle gloss accent
			vec2 lip = (face - vec2(0.000, original ? 1.299 : 1.302)) / vec2(0.0145, 0.0038);
			albedo = mix(albedo, vec3(0.84, 0.25, 0.30), (original ? 0.18 : 0.34) * exp(-dot(lip, lip)));
			vec2 chin_dimple = (face - vec2(0.000, original ? 1.2915 : 1.2945)) / vec2(0.0105, 0.0030);
			albedo *= mix(vec3(1.0), vec3(0.86, 0.65, 0.66), exp(-dot(chin_dimple, chin_dimple)) * 0.52);
			vec2 glint = (UV2 - vec2(-0.002, original ? 1.297 : 1.300)) / vec2(0.004, 0.0011);
			self_emis += vec3(0.045, 0.036, 0.031) * exp(-dot(glint, glint));
		} else if (part_type == 3 && UV2.y < 1.315) {
			albedo = mix(albedo, vec3(0.42, 0.13, 0.14), original ? 0.37 : 0.72);
		} else if (part_type == 12) {
			vec3 neck_base = vec3(0.94, 0.76, 0.70);
			float shade = smoothstep(1.242, 1.279, UV2.y) * (1.0 - smoothstep(0.008, 0.037, abs(UV2.x)));
			neck_base *= mix(vec3(1.0), vec3(0.88, 0.75, 0.74), shade);
			albedo = mix(neck_base, albedo, 0.19 * smoothstep(0.31, 0.56, albedo.r));
		} else if (part_type == 10) {
			float silk = dot(albedo, vec3(0.26, 0.58, 0.16));
			vec3 weave = vec3(0.28, 0.26, 0.42) + iris_tint.rgb * 0.17;
			float falloff = 1.0 - 0.44 * smoothstep(0.51, 0.71, UV2.y);
			albedo = mix(albedo, silk * weave + vec3(0.008, 0.007, 0.018), 0.92) * falloff;
			if (wardrobe == 3 || wardrobe == 4) {
				float u = abs(UV2.x);
				float y = UV2.y;
				float band = y + 0.22 * abs(u - 0.064);
				float aa = band_aa;
				float seam = smoothstep(0.084, 0.093, u);
				float fold = 1.0 - smoothstep(0.013, 0.042, abs(band - 0.47));
				vec3 dye = (wardrobe == 3)
					? vec3(0.030, 0.044, 0.105)
					: vec3(0.018, 0.052, 0.068);
				dye *= 0.86 + 0.20 * seam;
				dye *= 1.0 - 0.18 * fold;
				if (wardrobe == 3) {
					float piping = 1.0 - smoothstep(0.0, 0.002 + piping_aa, abs(u - 0.096));
					dye += vec3(0.075, 0.082, 0.125) * piping;
					float stripe = 1.0 - smoothstep(0.003, 0.003 + aa, abs(band - 0.562));
					float line = 1.0 - smoothstep(0.001, 0.001 + aa, abs(band - 0.552));
					dye += vec3(0.92, 0.14, 0.032) * stripe + vec3(0.36, 0.44, 0.54) * line;
				} else {
					float diamond = abs(fract((u - 0.064) * 31.0 + 0.5) - 0.5) + abs(fract(y * 18.0 + 0.5) - 0.5);
					float knit = 1.0 - smoothstep(0.0, 0.045 + knit_aa, abs(diamond - 0.5));
					dye += vec3(0.014, 0.028, 0.032) * knit;
					dye += vec3(0.42, 0.24, 0.08) * (1.0 - smoothstep(0.001, 0.001 + aa, abs(band - 0.582)));
				}
				albedo = mix(albedo, dye, smoothstep(0.153, 0.176, y));
			}
		}
	}

	if (part_type == 10) {
		float ndv = max(dot(safe_normalize(NORMAL), view_vs), 0.0);
		float silk_curve = pow(ndv, 1.45) * (1.0 - ilm_metal);
		float sheen_w = (wardrobe == 3 || wardrobe == 4) ? 0.26 : 0.50;
		albedo = mix(albedo * 0.92, albedo * vec3(1.12, 1.04, 1.02) + vec3(0.048, 0.034, 0.038), silk_curve * sheen_w);
	}

	// Live signed first-order curvature fold shading + GPU ripple normal tilt + violet silk brocade weave for Keqing cloth
	if (player_skin && wardrobe < 0 && (part_type == 6 || part_type == 9 || part_type == 11 || part_type == 13)) {
		float cloth_w = (part_type == 6) ? (1.0 - smoothstep(0.18, 0.45, ilm_metal)) : 1.0;
		NORMAL = fold_cloth_normal(safe_normalize(NORMAL), dp_dx, dp_dy, shift_dx, shift_dy);
		vec2 folds = fold_weights(curve) * cloth_w;
		albedo *= mix(vec3(1.0), vec3(0.76, 0.72, 0.90), folds.x * 0.42);
		albedo *= 1.0 + 0.068 * folds.y;
		float weave_a = thread_wave(phases.x, widths.x);
		float weave_b = thread_wave(phases.y, widths.y);
		NORMAL = woven_normal(NORMAL, dp_dx, dp_dy, warp_dx, warp_dy, vec2(weave_a, weave_b), 0.047 * cloth_w);
		albedo *= 1.0 + (0.024 * weave_a + 0.019 * weave_b) * cloth_w;
		albedo = silk_pattern(albedo, phases, widths, cloth_w);
	}

	// 5. Output exposure-calibrated ALBEDO (automatically multiplied with DIFFUSE_LIGHT by Godot 4.4!)
	//    and calibrated anime shadow floor + emissives in EMISSION.
	vec3 shadow_col;
	vec3 lit_col;
	vec3 sss_col;
	get_part_palettes(part_type, shadow_col, lit_col, sss_col);

	vec3 base_col_exp = albedo * albedo_exposure;
	float floor_bounce = 1.0 - smoothstep(-0.82, 0.22, n_ws.y);
	vec3 bounce_tint = (part_type == 0 || part_type == 12) ? vec3(0.042, 0.052, 0.072) : vec3(0.055, 0.075, 0.105);
	vec3 shadow_floor = base_col_exp * (shadow_col + bounce_tint * floor_bounce);

	float fw = clamp(flash_amount, 0.0, 1.0);
	ALBEDO = base_col_exp;
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = mix(shadow_floor + self_emis, flash_color, fw);
}

// Pure view-space HoYoverse cel lighting (Godot 4.4 automatically multiplies DIFFUSE_LIGHT * ALBEDO!)
void eval_hoyoverse_cel(
	vec3 base_albedo_exp,
	vec3 n_vs,
	vec3 v_vs,
	vec3 l_vs,
	float real_shadow,
	vec2 uv,
	vec2 response,
	vec4 ilm,
	vec3 hair_up_vs,
	out vec3 out_diff_factor,
	out vec3 out_spec_add
) {
	vec3 shadow_col;
	vec3 lit_col;
	vec3 sss_col;
	get_part_palettes(part_type, shadow_col, lit_col, sss_col);

	float ilm_metal = ilm.r;
	float ilm_ao = ilm.g;
	float ilm_spec = ilm.b;

	float ndl = dot(n_vs, l_vs);
	float ndv = max(dot(n_vs, v_vs), 0.0);
	vec3 h_vs = safe_normalize(l_vs + v_vs);
	float ndh = max(dot(n_vs, h_vs), 0.0);

	out_diff_factor = vec3(0.0);
	out_spec_add = vec3(0.0);
	float rim_amt = 0.0;
	vec3 rim_col = vec3(0.96, 0.93, 1.0);

	if (part_type == 0) {
		// Authentic HoYoverse Face SDF + Real 4096 Bangs-on-Forehead Shadow + Peach-Coral SSS Terminator!
		vec3 hf = safe_normalize(v_head_fwd_vs);
		vec3 hl = safe_normalize(v_head_left_vs);
		vec2 l_proj = vec2(dot(l_vs, hf), dot(l_vs, hl));
		float l_len = length(l_proj);
		float fdotl = (l_len > 0.001) ? (l_proj.x / l_len) : 1.0;
		float fdotleft = (l_len > 0.001) ? (l_proj.y / l_len) : 0.0;

		float sdf_lit;
		float sss_sdf = 0.0;
		if (use_face_sdf) {
			float sdf_val = face_field(face_sdf_tex, uv, -fdotleft);
			float softness = max(face_sdf_softness, 0.001);
			float thresh = -0.5 * fdotl + 0.5 + face_sdf_offset;
			sdf_lit = smoothstep(thresh - softness, thresh + softness, sdf_val);
			sss_sdf = smoothstep(thresh - 0.095, thresh, sdf_val)
				* (1.0 - smoothstep(thresh, thresh + 0.075, sdf_val));
		} else {
			sdf_lit = smoothstep(-0.36, 0.24, ndl);
			sss_sdf = smoothstep(-0.42, -0.06, ndl) * (1.0 - smoothstep(-0.06, 0.30, ndl));
		}

		float cast_w = mix(0.24, 1.0, real_shadow);
		float face_lit = sdf_lit * cast_w;
		float sss_band = skin_boundary(sss_sdf, sdf_lit, real_shadow);

		out_diff_factor = (lit_col - shadow_col) * face_lit + sss_col * sss_band;
		rim_amt = pow(clamp(1.0 - ndv, 0.0, 1.0), 4.4) * smoothstep(0.05, 0.72, ndl) * real_shadow * 0.065;
		rim_col = vec3(1.0, 0.94, 0.88);
	} else if (part_type == 12) {
		float wrap_ndl = smoothstep(-0.22, 0.16, ndl);
		float lit_w = wrap_ndl * mix(0.24, 1.0, real_shadow);
		float sss_n = smoothstep(-0.30, -0.02, ndl) * (1.0 - smoothstep(-0.02, 0.26, ndl));
		float sss_band = skin_boundary(sss_n, wrap_ndl, real_shadow);
		out_diff_factor = (lit_col - shadow_col) * lit_w + sss_col * sss_band;
		rim_amt = pow(clamp(1.0 - ndv, 0.0, 1.0), 4.0) * smoothstep(-0.08, 0.68, ndl) * real_shadow * 0.085;
		rim_col = vec3(1.0, 0.94, 0.89);
	} else if (part_type == 1 || part_type == 2 || part_type == 3) {
		float eye_lit = smoothstep(-0.48, 0.36, ndl) * mix(0.62, 1.0, real_shadow);
		out_diff_factor = (lit_col - shadow_col) * eye_lit;
		if (part_type == 2) {
			float dynamic_glint = smoothstep(0.86, 0.97, ndh) * real_shadow * 0.18;
			out_spec_add = vec3(1.0, 0.97, 1.0) * dynamic_glint;
		}
	} else if (part_type == 4 || part_type == 5) {
		float hl = 0.5 * ndl + 0.5;
		float sh_val = clamp(hl * (0.50 + 0.66 * ilm_ao) * mix(0.32, 1.0, real_shadow), 0.0, 1.0);
		float ramp = smoothstep(0.37, 0.49, sh_val);
		float term_band = smoothstep(0.30, 0.43, sh_val) * (1.0 - smoothstep(0.43, 0.58, sh_val));
		out_diff_factor = (lit_col - shadow_col) * ramp + sss_col * term_band;

		// Live strand-following anisotropic Hair Angel-Ring + sunlit backlit silk halo!
		float strand_wave = 0.044 * sin(uv.x * 78.0 + uv.y * 12.0) + 0.024 * sin(uv.x * 160.0 - uv.y * 18.0) + 0.012 * sin(uv.x * 310.0);
		float band = hair_band(n_vs, safe_normalize(hair_up_vs), l_vs, v_vs, strand_wave, 0.23, response.y);
		float hair_mask = ilm_spec * (1.0 - ilm_metal);
		float angel_ring = band * hair_mask
			* smoothstep(-0.20, 0.48, ndl) * smoothstep(0.12, 0.52, ndv) * mix(0.22, 1.0, real_shadow);
		out_spec_add += vec3(0.97, 0.93, 1.0) * angel_ring * 0.36 * albedo_exposure;
		float b_rim = hair_backlit_rim(n_vs, v_vs, l_vs, (part_type == 5) ? 0.85 : 0.45);
		out_spec_add += vec3(0.92, 0.82, 1.0) * b_rim * 0.24 * (1.0 - ilm_metal) * mix(0.30, 1.0, real_shadow) * albedo_exposure;

		if (ilm_metal > 0.05) {
			vec2 mc_uv = vec2(0.5 * n_vs.x + 0.5, 1.0 - (0.5 * n_vs.y + 0.5));
			vec3 mc = textureLod(metal_map, mc_uv, 0.0).rgb;
			float gold_glint = (pow(ndh, 22.0) * 0.78 + 0.30) * mix(0.35, 1.0, real_shadow);
			out_spec_add += base_albedo_exp * vec3(1.28, 1.02, 0.52) * mc * gold_glint * ilm_metal * 0.85;
		}
		rim_amt = pow(clamp(1.0 - ndv, 0.0, 1.0), 3.4) * smoothstep(-0.18, 0.65, ndl) * mix(0.35, 1.0, real_shadow) * 0.18;
	} else if (part_type == 8) {
		out_diff_factor = (lit_col - shadow_col) * smoothstep(-0.3, 0.5, ndl);
	} else {
		float hl = 0.5 * ndl + 0.5;
		float sh_val = clamp(hl * (0.46 + 0.70 * ilm_ao) * mix(0.28, 1.0, real_shadow), 0.0, 1.0);
		float ramp = smoothstep(0.38, 0.50, sh_val);
		float term_band = smoothstep(0.31, 0.44, sh_val) * (1.0 - smoothstep(0.44, 0.58, sh_val));
		out_diff_factor = (lit_col - shadow_col) * ramp + sss_col * term_band;

		float spec_boost = (part_type == 6 && wardrobe >= 0) ? 0.24 : 0.16;
		float satin = satin_lobe(ndh, response.x, 16.0) * max(ilm_spec, (part_type == 6 && wardrobe >= 0) ? 0.42 : 0.0)
			* (1.0 - ilm_metal) * spec_boost * mix(0.25, 1.0, real_shadow);
		out_spec_add += vec3(0.96, 0.94, 1.0) * satin * albedo_exposure;

		// Dual-lobe velvet/satin sheen + backlit thin-silk translucent rim SSS for Keqing's pleated skirt, lotus cloak & ribbons
		if (player_skin && wardrobe < 0 && (part_type == 9 || part_type == 11 || part_type == 13)) {
			float sheen = velvet_sheen(ndv, ndl, response.x);
			out_spec_add += vec3(0.88, 0.80, 1.0) * sheen * (1.0 - ilm_metal) * 0.20 * mix(0.25, 1.0, real_shadow) * albedo_exposure;
			float back_view = pow(clamp(dot(-l_vs, v_vs), 0.0, 1.0), 2.4);
			float back_side = smoothstep(-0.45, 0.35, -ndl);
			float edge_trans = 0.34 + 0.66 * pow(clamp(1.0 - ndv, 0.0, 1.0), 1.7);
			out_spec_add += vec3(0.80, 0.60, 1.0) * back_view * back_side * edge_trans * (1.0 - ilm_metal) * 0.28 * albedo_exposure;
		}

		float metal_w = (part_type == 7) ? max(ilm_metal, 0.72) : ilm_metal;
		if (metal_w > 0.04) {
			vec2 mc_uv = vec2(0.5 * n_vs.x + 0.5, 1.0 - (0.5 * n_vs.y + 0.5));
			vec3 mc = textureLod(metal_map, mc_uv, 0.0).rgb;
			float glint = (pow(ndh, 24.0) * 0.88 + 0.30) * mix(0.35, 1.0, real_shadow);
			vec3 gold_spec = base_albedo_exp * vec3(1.30, 1.04, 0.52) * mc * glint * metal_w * 0.90;
			float gpk = max(gold_spec.r, max(gold_spec.g, gold_spec.b));
			out_spec_add += gold_spec * (0.38 / (0.38 + gpk + 1e-4));
		}

		rim_amt = pow(clamp(1.0 - ndv, 0.0, 1.0), 3.3) * smoothstep(-0.18, 0.65, ndl) * mix(0.30, 1.0, real_shadow) * 0.16;
		rim_col = (part_type == 10) ? vec3(0.84, 0.80, 0.96) : vec3(0.95, 0.93, 1.0);
	}

	out_diff_factor = max(out_diff_factor, vec3(0.0));
	out_spec_add = max(out_spec_add + rim_col * rim_amt * albedo_exposure, vec3(0.0));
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
		eval_hoyoverse_cel(ALBEDO, n_vs, v_vs, l_vs, real_shadow, v_uv, v_response, v_material, v_live_hair_up, diff_f, spec_add);
		SPECULAR_LIGHT += key_radiance(ALBEDO, diff_f, spec_add, LIGHT_COLOR) * visibility;
	} else {
		float guard = (part_type < 4 || part_type == 12) ? 0.34 : 1.0;
		vec3 fill = fill_response(n_vs, v_vs, l_vs, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL);
		DIFFUSE_LIGHT = add_fill(DIFFUSE_LIGHT, fill, guard * visibility);
	}
}
