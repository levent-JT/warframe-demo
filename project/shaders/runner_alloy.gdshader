shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_always;

// AAA Titanfall 2 / Warframe / ZZZ Tactical Armored Pilot & 3rd-Person Alloy Shader (Forward+)
// Channels encoded in COLOR.a (finish):
//   < 0.12 : Luminous energy visor & tactical inlays
//   0.12..0.32 : Matte ceramic-composite armor plating (tactical squad accents on enemy pilots)
//   ~ 0.40 : Micro-hex woven Kevlar / carbon ballistic undersuit & polymer grips
//   0.75..0.93 : Machined satin titanium joints & brushed metal weapon hardware
//   >= 0.93 : Optical visor / tactical lens glass

uniform vec3 light_color : source_color = vec3(0.16, 0.92, 1.0);
uniform vec3 enamel = vec3(1.0);
uniform int livery = 0;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 frame;
varying float finish;

void vertex() {
	frame = VERTEX;
	finish = COLOR.a;
}

#include "hard_surface.gdshaderinc"

uniform bool far_suit = false;
uniform bool has_uv = false;
void fragment() {
	vec3 tint = COLOR.rgb;
	float is_emissive = 1.0 - step(0.12, finish);
	float is_ceramic = step(0.12, finish) * (1.0 - step(0.32, finish));
	float fabric = 1.0 - step(0.03, abs(finish - 0.4));
	float glass = step(0.93, finish);
	float alloy = step(0.75, finish) * (1.0 - glass);
	float neutral_plate = (1.0 - is_emissive) * (1.0 - is_ceramic) * (1.0 - fabric) * (1.0 - alloy) * (1.0 - glass);

	// Preserve smooth geometric normal for artifact-free screen-space rim projection
	vec3 geo_n = safe_normalize(NORMAL);
	float ndv = clamp(dot(geo_n, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.6);
	float enamel_chroma = max(enamel.r, max(enamel.g, enamel.b)) - min(enamel.r, min(enamel.g, enamel.b));
	bool is_enemy_livery = (livery == 0) && (enamel_chroma > 0.5);
	// Draw-uniform LOD. No seam derivatives, microstructure or depth fetch on the far mesh.
	if (!far_suit) {
		float suit_uv = has_uv ? 1.0 : 0.0;
		vec2 mat_uv = has_uv ? UV : vec2(frame.z * 2.6 + frame.x * 1.4, frame.y * 2.6);

		// Armor panel seam grooves, cross-panel CNC cuts, and raised chamfered bevel lips
		float u = abs(mat_uv.x) + 0.09 * sin(4.2 * mat_uv.y);
		float seam_w = max(0.008, fwidth(u));
		float seam_mask = (1.0 - smoothstep(0.0, 0.14, seam_w)) * (1.0 - fabric) * (1.0 - is_emissive) * (1.0 - glass);
		float seam_dist = min(abs(u - 0.55), abs(u - 0.86));
		float groove = (1.0 - smoothstep(0.0025, 0.010 + seam_w, seam_dist)) * seam_mask;
		float lip = (1.0 - smoothstep(0.0, 0.015 + seam_w, abs(seam_dist - 0.026))) * seam_mask;

		float seam_y_w = max(0.008, fwidth(mat_uv.y));
		float seam_y_mask = (1.0 - smoothstep(0.0, 0.14, seam_y_w)) * suit_uv * (is_ceramic + neutral_plate);
		float y_cut_dist = min(abs(mat_uv.y - 0.32), abs(mat_uv.y - 0.72));
		float y_groove = (1.0 - smoothstep(0.0025, 0.009 + seam_y_w, y_cut_dist)) * seam_y_mask;
		float y_lip = (1.0 - smoothstep(0.0, 0.014 + seam_y_w, abs(y_cut_dist - 0.022))) * seam_y_mask;

		float total_groove = clamp(groove + y_groove * 0.85, 0.0, 1.0);
		float total_lip = clamp(lip + y_lip * 0.75, 0.0, 1.0);

		// Two-tone matte graphite sub-panel split mask for hard-surface Runner composite armor
		float flank_block = smoothstep(0.55 - seam_w, 0.55 + seam_w, u) * (1.0 - smoothstep(0.86 - seam_w, 0.86 + seam_w, u));
		float cap_block = (1.0 - smoothstep(0.24 - seam_y_w, 0.24 + seam_y_w, mat_uv.y)) * smoothstep(0.32 - seam_w, 0.32 + seam_w, u);
		float graphite_panel = clamp(flank_block + cap_block * 0.85, 0.0, 1.0) * suit_uv;

		// Detect hostile tactical squad enamel (keeps enemy Runners sleek dark-ceramic + crimson accents)
		float z = frame.z + 0.51 * frame.y;
		float micro = max(0.0004, fwidth(z) * 0.65);
		float leaf = abs(fract(frame.y * 23.0) - 0.5) + abs(fract(z * 13.0) - 0.5);
		float leaf_aa = fwidth(leaf);
		float band_coord = u * 1.65 + mat_uv.y * 0.45;
		float band_aa = max(0.006, fwidth(band_coord));
		float stripe_aa = max(0.005, fwidth(u));
		// Micro-surface detail: Kevlar micro-hex weave (fabric), brushed titanium (alloy), ceramic matte grain
		vec2 hex_uv = mat_uv * 92.0;
		float hex_lod = 1.0 - smoothstep(0.32, 1.55, max(fwidth(hex_uv.x), fwidth(hex_uv.y)));
		vec2 hw = hex_weave(hex_uv);

		float brush_phase = mat_uv.x * 240.0 + sin(mat_uv.y * 24.0) * 1.4;
		float brush_lod = 1.0 - smoothstep(0.45, 2.4, fwidth(brush_phase));
		float raw_brush = (0.62 * sin(brush_phase) + 0.38 * sin(mat_uv.x * 470.0 + mat_uv.y * 42.0));

		float brush = brush_lod * raw_brush;
		float grain_phase = dot(mat_uv, vec2(158.0, 271.0));
		float grain_lod = 1.0 - smoothstep(0.50, 2.60, fwidth(grain_phase));
		float ceramic_grain = grain_lod * sin(grain_phase) * sin(mat_uv.y * 197.0 - mat_uv.x * 131.0);

		float edge_wear = bevel_mask(fwidth(geo_n), 1.4, 0.20, (1.0 - fabric) * (1.0 - is_emissive) * (1.0 - glass));
		// Differentiate only raw height channels, then filter the slopes.
		vec4 height_raw = vec4(
			0.68 * inv_smoothstep(0.0, 0.023, abs(seam_dist - 0.026)) - 1.05 * inv_smoothstep(0.0025, 0.018, seam_dist),
			0.51 * inv_smoothstep(0.0, 0.022, abs(y_cut_dist - 0.022)) - 0.89 * inv_smoothstep(0.0025, 0.017, y_cut_dist),
			hw.y, raw_brush);
		vec4 weights = vec4(0.88 * seam_mask, 0.88 * seam_y_mask, 0.55 * fabric * hex_lod, 0.08 * alloy * brush_lod);
		vec2 slope = vec2(dot(dFdx(height_raw), weights), dot(dFdy(height_raw), weights));
		NORMAL = relief_normal(geo_n, dFdx(VERTEX), dFdy(VERTEX), slope, mix(0.0017, 0.0006, fabric), 0.38);

		vec3 base_emission = vec3(0.0);

		if (livery > 0) {
			// Weapon custom hero liveries registered cleanly in weapon local frame
			bool flight = livery == 1;
			bool elation = livery == 3;
			vec3 paint = flight ? vec3(0.066, 0.116, 0.225) : (elation ? vec3(0.045, 0.032, 0.095) : vec3(0.014, 0.116, 0.106));
			vec3 trim = flight ? vec3(0.96, 0.11, 0.025) : (elation ? vec3(0.92, 0.62, 0.18) : vec3(0.81, 0.425, 0.116));
			vec3 crimson = vec3(0.88, 0.08, 0.22);
			vec3 pearl = vec3(0.69, 0.74, 0.85);
			float distance_to_line = abs(fract((z + 0.025) / 0.166) - 0.5) * 0.166;
			float inlay = 1.0 - smoothstep(0.001, 0.002 + micro, distance_to_line);
			float stripe = 1.0 - smoothstep(0.005, 0.006 + micro, abs(distance_to_line - 0.012));
			float side = smoothstep(0.01, 0.024, abs(frame.x));
			float panel = side * (1.0 - smoothstep(0.064, 0.086, abs(frame.y - 0.026)));
			float diamonds = 1.0 - smoothstep(0.005, 0.036 + leaf_aa, abs(leaf - 0.5));
			if (is_emissive > 0.5) {
				if (elation) {
					// Radiant crimson-gold Elation luminous energy cells
					float cell_wave = clamp(0.5 + 0.5 * sin(z * 28.0) + fresnel * 0.45, 0.0, 1.0);
					tint = mix(vec3(0.96, 0.12, 0.30), vec3(1.0, 0.78, 0.24), cell_wave * 0.68);
					base_emission = tint * (1.28 + 0.42 * fresnel);
				} else {
					tint = flight ? vec3(0.078, 0.38, 0.91) : vec3(0.036, 0.68, 0.355);
					base_emission = tint * (1.15 + 0.35 * fresnel);
				}
			} else {
				float value = max(tint.r, max(tint.g, tint.b));
				if (alloy > 0.5 && (value > 0.19 || tint.r > tint.b * 1.2)) {
					tint = mix(tint, flight ? pearl : trim, elation ? 0.76 : 0.70);
				} else if (fabric < 0.5 && value > 0.036) {
					tint = mix(tint * 0.58, paint, 0.40 + 0.53 * side);
					if (elation) {
						// Elation crimson racing stripes & Harlequin diamond inlay panels + burnished gold filigree
						float harl_cell = smoothstep(0.5 - max(0.006, leaf_aa), 0.5 + max(0.006, leaf_aa), leaf);
						tint = mix(tint, crimson, 0.74 * panel * harl_cell);
						tint = mix(tint, crimson, 0.86 * panel * stripe);
						tint = mix(tint, trim, panel * clamp(inlay + diamonds * 0.72, 0.0, 1.0));
					} else {
						tint = mix(tint, flight ? trim : pearl, (flight ? 0.84 : 0.39) * panel * stripe);
						tint = mix(tint, flight ? pearl : trim, panel * inlay);
						if (!flight) {
							tint += diamonds * trim * panel * 0.097;
						}
					}
				} else {
					tint *= elation ? vec3(0.70, 0.62, 0.84) : vec3(0.76, 0.84, 0.95);
				}
			}
		} else if (is_emissive > 0.5) {
			// Crisp luminous optical visor & energy cells
			float scan = 0.88 + 0.12 * sin(mat_uv.y * 180.0);
			tint = light_color * max(tint, vec3(0.78)) * scan;
			base_emission = tint * (1.72 + 0.55 * fresnel);
		} else if (is_ceramic > 0.5) {
			if (is_enemy_livery) {
				// Sleek matte charcoal-titanium ceramic composite + crisp tactical crimson squad striping
				vec3 base_ceramic = vec3(0.148, 0.168, 0.202);
				vec3 squad_accent = clamp(enamel * vec3(0.24, 0.44, 0.44), vec3(0.02), vec3(0.90));
				float band_dist = abs(fract(band_coord) - 0.5);
				float accent_stripe = 1.0 - smoothstep(0.075 - band_aa, 0.075 + band_aa, band_dist);
				float accent_pin = (1.0 - smoothstep(0.012 - band_aa, 0.012 + band_aa, abs(band_dist - 0.115))) * 0.72;
				float accent_mask = clamp(accent_stripe * 0.85 + accent_pin + total_lip * 0.65, 0.0, 1.0);
				tint = mix(base_ceramic, squad_accent, accent_mask);
			} else {
				// Matte Titanfall/Destiny composite ceramic + two-tone graphite blocking + cyan/orange competition accents
				float c_sat = max(tint.r, max(tint.g, tint.b)) - min(tint.r, min(tint.g, tint.b));
				vec3 lunar_ceramic = tint * 1.42 + vec3(0.036, 0.044, 0.056);
				vec3 matte_graphite = vec3(0.122, 0.142, 0.170);
				vec3 suited_ceramic = mix(lunar_ceramic, matte_graphite, graphite_panel * 0.92);
				if (has_uv) {
					float cyan_stripe = (1.0 - smoothstep(0.021 - stripe_aa, 0.021 + stripe_aa, abs(u - 0.495))) * seam_mask;
					float y_mid_band = smoothstep(0.28, 0.31, mat_uv.y) * (1.0 - smoothstep(0.70, 0.73, mat_uv.y));
					float orange_pin = (1.0 - smoothstep(0.011 - stripe_aa, 0.011 + stripe_aa, abs(u - 0.435))) * y_mid_band * seam_mask;
					vec3 cyan_accent = mix(vec3(0.04, 0.72, 0.84), light_color, 0.40);
					vec3 orange_accent = vec3(0.94, 0.34, 0.05);
					suited_ceramic = mix(suited_ceramic, cyan_accent, cyan_stripe * 0.92);
					suited_ceramic = mix(suited_ceramic, orange_accent, orange_pin * 0.92);
				}
				tint = mix(suited_ceramic, tint * enamel * 1.15, smoothstep(0.025, 0.075, c_sat));
			}
		} else if (fabric > 0.5) {
			// Deep matte woven carbon-Kevlar ballistic undersuit
			tint = tint * 1.48 + vec3(0.016, 0.020, 0.028);
		} else if (alloy > 0.5) {
			// Machined satin titanium joints & anodized steel hardware
			float max_rgb = max(tint.r, max(tint.g, tint.b));
			float mid_metal = smoothstep(0.042, 0.072, max_rgb) * (1.0 - smoothstep(0.14, 0.21, max_rgb));
			vec3 satin_ti = tint * 1.46 + vec3(0.062, 0.070, 0.084);
			tint = mix(tint * 1.12, satin_ti, mid_metal);
		} else if (neutral_plate > 0.5) {
			// Crisp two-tone matte lunar-ceramic & tactical graphite composite armor plates
			float raw_val = max(tint.r, max(tint.g, tint.b));
			if (has_uv && !is_enemy_livery) {
				float is_shell = smoothstep(0.082, 0.108, raw_val);
				vec3 shell_ceramic = tint * 1.36 + vec3(0.032, 0.038, 0.048);
				vec3 slate_graphite = tint * 1.16 + vec3(0.016, 0.020, 0.028);
				vec3 sub_graphite = vec3(0.118, 0.136, 0.162);
				vec3 plate_col = mix(slate_graphite, mix(shell_ceramic, sub_graphite, graphite_panel * 0.92), is_shell);
				float limb_band = smoothstep(0.34, 0.36, mat_uv.y) * (1.0 - smoothstep(0.52, 0.54, mat_uv.y));
				float orange_pip = smoothstep(0.54, 0.56, mat_uv.y) * (1.0 - smoothstep(0.61, 0.63, mat_uv.y));
				float micro_line = (1.0 - smoothstep(0.013 - stripe_aa, 0.013 + stripe_aa, abs(u - 0.505))) * seam_mask * is_shell;
				vec3 cyan_accent = mix(vec3(0.04, 0.72, 0.84), light_color, 0.40);
				plate_col = mix(plate_col, cyan_accent, micro_line * limb_band * 0.86);
				plate_col = mix(plate_col, vec3(0.94, 0.34, 0.05), micro_line * orange_pip * 0.88);
				tint = plate_col;
			} else {
				tint = tint * 1.36 + vec3(0.030, 0.035, 0.042);
			}
		}
		// Apply crisp CNC panel groove darkening, beveled chamfer edge-wear catchlight & micro-surface tone
		tint *= 1.0 - total_groove * 0.72 + total_lip * 0.28;
		vec3 wear_col = max(tint * 1.24 + vec3(0.062, 0.072, 0.086), vec3(0.24, 0.27, 0.31));
		tint = mix(tint, wear_col, edge_wear * (0.28 + 0.14 * alloy));
		float fabric_mod = 1.0 + hex_lod * (hw.y * 0.20 - (1.0 - hw.x) * 0.16);
		float plate_mod = 1.0 + ceramic_grain * 0.038 + alloy * brush * 0.058;
		ALBEDO = tint * mix(plate_mod, fabric_mod, fabric);

		// Physically grounded Titanfall 2 / Destiny 2 / THE FINALS matte tactical composite PBR channels
		float met = (0.08 + edge_wear * 0.24) * (is_ceramic + neutral_plate) + 0.86 * alloy + 0.08 * glass + 0.15 * is_emissive;
		METALLIC = clamp(met * (1.0 - fabric), 0.0, 0.96);

		float rough_ceramic = 0.62 + ceramic_grain * 0.030;
		float rough_fabric = 0.80 + hex_lod * ((1.0 - hw.y) * 0.10 - hw.x * 0.04);
		float rough_alloy = 0.26 + brush * 0.045;
		float rough = rough_ceramic * (is_ceramic + neutral_plate)
			+ rough_fabric * fabric
			+ rough_alloy * alloy
			+ 0.10 * glass
			+ 0.14 * is_emissive;
		ROUGHNESS = clamp(rough + total_groove * 0.22 - total_lip * 0.08 - edge_wear * 0.14, 0.10, 0.92);

		SPECULAR = 0.36 * (is_ceramic + neutral_plate) + 0.20 * fabric + 0.62 * alloy + 0.78 * glass + 0.50 * is_emissive;

		float cc = (0.03 * (is_ceramic + neutral_plate) + 0.14 * alloy + 0.88 * glass + 0.80 * is_emissive) * (1.0 - total_groove) * (1.0 - fabric);
		CLEARCOAT = cc;
		CLEARCOAT_ROUGHNESS = mix(0.36, 0.06, clamp(glass + is_emissive, 0.0, 1.0));

		// Forward+ Screen-Space Depth-Difference Rim Light + Subtle Fresnel Silhouette Separation
		float cur_depth = max(-VERTEX.z, 0.05);
		float rim_px = clamp(2.4 / max(cur_depth * 0.20, 0.80), 1.1, 2.8);
		vec2 probe_uv = rim_probe(SCREEN_UV, geo_n, rim_px, VIEWPORT_SIZE);
		float neighbor_depth = sample_linear_depth(probe_uv, INV_PROJECTION_MATRIX, cur_depth);
		float ss_edge = rim_edge(cur_depth, neighbor_depth, 0.08, 0.34);
		float ss_rim = ss_edge * pow(1.0 - ndv, 1.45);

		vec3 world_n = safe_normalize((INV_VIEW_MATRIX * vec4(geo_n, 0.0)).xyz);
		float sky_bias = smoothstep(-0.35, 0.72, world_n.y);
		vec3 rim_tint = is_enemy_livery
			? mix(vec3(0.88, 0.92, 1.0), light_color, 0.44)
			: ((livery == 3) ? vec3(1.0, 0.74, 0.46) : mix(vec3(0.82, 0.91, 1.0), light_color, 0.24));
		float rim_energy = (ss_rim * 0.34 + fresnel * (0.04 + 0.06 * sky_bias)) * (1.0 - fabric * 0.42);

		EMISSION = base_emission + rim_tint * rim_energy * (1.0 - is_emissive);
	} else {
		vec3 accent = clamp(enamel * vec3(0.24, 0.44, 0.44), vec3(0.02), vec3(0.90));
		vec3 plate = is_enemy_livery ? mix(vec3(0.148, 0.168, 0.202), accent, 0.22) : tint * 1.35;
		vec3 base = mix(tint * 1.32 + vec3(0.022), plate, is_ceramic);
		ALBEDO = mix(base, light_color * 0.8, is_emissive);
		ROUGHNESS = 0.63 + 0.17 * fabric - 0.32 * alloy - 0.42 * glass;
		METALLIC = 0.08 + 0.78 * alloy;
		SPECULAR = 0.36 + 0.24 * alloy - 0.16 * fabric;
		CLEARCOAT = 0.14 * alloy + 0.7 * glass;
		CLEARCOAT_ROUGHNESS = 0.3;
		EMISSION = light_color * is_emissive * 1.5 + vec3(0.032, 0.038, 0.048) * fresnel;
	}
}
