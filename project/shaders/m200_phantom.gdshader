shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_always;

// CrossFire M200-Phantom (CF M200-幻影 / 幻神) Forward+ Heroic Sniper Shader
// Compatible with armor_foundry.gd COLOR.rgb + COLOR.a channel encoding:
//   < 0.12     : Animated breathing energy core & flowing plasma veins (<0.06 cyan-blue, 0.06..0.12 crimson-gold crest)
//   0.12..0.32 : Stealth matte obsidian-ceramic (<0.22) & brushed silver-titanium stealth cowls (0.22..0.32)
//   ~ 0.40     : Micro-hex woven carbon-Kevlar grip, cheek rest & recoil pad
//   0.75..0.93 : Machined gunmetal, brushed silver-titanium, chrome rods & heroic gold trim
//   >= 0.93    : Sapphire anti-reflective optic glass & translucent magazine window

uniform vec3 core_color_a : source_color = vec3(0.10, 0.85, 1.0);
uniform vec3 core_color_b : source_color = vec3(0.24, 0.52, 1.0);
uniform vec3 crest_color : source_color = vec3(1.0, 0.30, 0.42);
uniform vec3 gold_accent : source_color = vec3(0.95, 0.76, 0.30);
uniform float pulse_speed = 4.2;
uniform int livery = 0;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 frame;
varying float finish;

void vertex() {
	frame = VERTEX;
	finish = COLOR.a;
}

#include "hard_surface.gdshaderinc"

void fragment() {
	vec3 tint = COLOR.rgb;
	float is_emissive = 1.0 - step(0.12, finish);
	float is_crest_node = step(0.06, finish) * is_emissive;
	float is_stealth = step(0.12, finish) * (1.0 - step(0.32, finish));
	float is_ti_cowl = smoothstep(0.20, 0.24, finish) * is_stealth;
	float is_obsidian = is_stealth * (1.0 - is_ti_cowl);
	float fabric = 1.0 - step(0.03, abs(finish - 0.40));
	float glass = step(0.93, finish);
	float alloy = step(0.75, finish) * (1.0 - glass);
	float neutral_plate = (1.0 - is_emissive) * (1.0 - is_stealth) * (1.0 - fabric) * (1.0 - alloy) * (1.0 - glass);

	vec3 geo_n = safe_normalize(NORMAL);
	float ndv = clamp(dot(geo_n, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.4);

	// Local-frame cylindrical/planar coordinates aligned to M200 barrel axis (-Z)
	vec2 mat_uv = vec2(frame.z * 2.8 + frame.x * 1.4, frame.y * 2.8);

	// Crisp CNC stealth panel seam grooves along chassis
	float diag_coord = frame.z * 6.2 + frame.y * 3.4;
	float seam_dist = abs(fract(diag_coord) - 0.5);
	float seam_aa = max(0.012, fwidth(diag_coord) * 1.2);
	float seam_mask = (1.0 - smoothstep(0.04, 0.22, seam_aa)) * (is_stealth + neutral_plate);
	float groove = (1.0 - smoothstep(0.008, 0.024 + seam_aa, seam_dist)) * seam_mask;
	float lip = (1.0 - smoothstep(0.0, 0.022 + seam_aa, abs(seam_dist - 0.036))) * seam_mask;

	// Anodized titanium longitudinal micro-brushing
	float detail = inv_smoothstep(2.5, 10.0, -VERTEX.z);
	float brush_phase = frame.y * 360.0 + frame.x * 140.0 + sin(frame.z * 26.0) * 1.2;
	float brush_lod = detail * (1.0 - smoothstep(0.45, 2.5, fwidth(brush_phase)));
	float raw_brush = (0.60 * sin(brush_phase) + 0.40 * sin(frame.y * 680.0 - frame.z * 32.0));

	// Ballistic carbon-Kevlar grip weave
	float brush = raw_brush * brush_lod;
	vec2 kevlar_uv = mat_uv * 96.0;
	float kevlar_lod = detail * (1.0 - smoothstep(0.32, 1.65, max(fwidth(kevlar_uv.x), fwidth(kevlar_uv.y))));
	vec2 kw = hex_weave(kevlar_uv);

	// Holographic phantom hexagonal shimmer across stealth obsidian & silver-titanium chassis
	vec2 phantom_uv = vec2(frame.z * 28.0 + frame.x * 11.0, frame.y * 28.0);
	float phantom_lod = detail * (1.0 - smoothstep(0.32, 1.85, max(fwidth(phantom_uv.x), fwidth(phantom_uv.y))));
	vec2 ph = hex_weave(phantom_uv);
	float hex_wire = (1.0 - smoothstep(0.04, 0.24, ph.x)) * phantom_lod;

	// Traveling plasma-wave pulse along the sniper barrel (-Z) & smooth breathing cadence
	float wave_phase = frame.z * 14.0 - TIME * pulse_speed;
	float wave = 0.5 + 0.5 * sin(wave_phase);
	float sub_wave = 0.5 + 0.5 * sin(frame.z * 25.0 - TIME * (pulse_speed * 1.55) + frame.y * 10.0);
	float breath = 0.5 + 0.5 * sin(TIME * 2.15);
	float scan_band = pow(0.5 + 0.5 * sin(frame.z * 8.0 - TIME * 2.25 + frame.y * 3.2), 3.4);

	// Screen-space geometric curvature chamfer metallic highlights
	float chamfer_hi = bevel_mask(fwidth(geo_n), 1.55, 0.18, (1.0 - fabric) * (1.0 - is_emissive) * (1.0 - glass));
	vec4 height_raw = vec4(
		0.62 * inv_smoothstep(0.0, 0.034, abs(seam_dist - 0.036)) - 0.96 * inv_smoothstep(0.008, 0.036, seam_dist),
		kw.y, raw_brush, inv_smoothstep(0.04, 0.24, ph.x));
	vec4 weights = vec4(0.82 * seam_mask, fabric * kevlar_lod * 0.52,
		(alloy + is_ti_cowl * 0.75) * brush_lod * 0.10, is_obsidian * phantom_lod * 0.16);
	vec2 slope = vec2(dot(dFdx(height_raw), weights), dot(dFdy(height_raw), weights));
	NORMAL = relief_normal(geo_n, dFdx(VERTEX), dFdy(VERTEX), slope, mix(0.0014, 0.00055, fabric), 0.36);

	vec3 base_emission = vec3(0.0);
	vec3 holo_emission = vec3(0.0);

	if (is_emissive > 0.5) {
		// Signature CF M200-幻神 / 幻影 animated breathing energy core & flowing plasma veins
		vec3 ice_to_blue = mix(core_color_b, core_color_a, 0.28 + 0.72 * wave);
		float crest_gate = smoothstep(0.76, 0.99, wave) * (0.42 + 0.58 * breath);
		vec3 crest_tint = mix(crest_color, gold_accent, 0.36 + 0.28 * sub_wave);
		vec3 primary_plasma = mix(ice_to_blue, crest_tint, crest_gate * 0.40);
		vec3 diode_plasma = mix(crest_color, gold_accent, 0.24 + 0.46 * wave);
		vec3 core_col = mix(primary_plasma, diode_plasma, is_crest_node);
		float core_energy = 2.35 + 1.25 * pow(wave, 2.0) + 0.38 * sub_wave + 0.50 * fresnel;
		tint = core_col * 0.72;
		base_emission = soft_peak(core_col * core_energy, mix(1.75, 1.35, is_crest_node), 1.1);
	} else if (is_stealth > 0.5) {
		// Two-tone stealth ceramic: deep carbon-obsidian + sleek satin gunmetal-titanium cowls
		// (calibrated so Layer-2 viewmodel IBL never washes dark stealth chassis out to white!)
		vec3 obs_col = tint * 0.72 + vec3(0.008, 0.011, 0.016);
		vec3 ti_col = tint * 0.54 + vec3(0.032, 0.040, 0.054);
		tint = mix(obs_col, ti_col, is_ti_cowl);

		// Crisp CF M200-幻影 phantom hexagonal energy interference shimmer across stealth body
		float holo_mask = hex_wire * (0.28 + 0.72 * scan_band) * (0.36 + 0.64 * fresnel);
		vec3 holo_col = mix(core_color_b, core_color_a, 0.40 + 0.60 * wave);
		holo_col = mix(holo_col, crest_color, smoothstep(0.84, 0.99, wave) * 0.22);
		tint = mix(tint, holo_col * 0.42 + tint * 0.65, holo_mask * 0.55);
		holo_emission = holo_col * holo_mask * mix(0.92, 0.48, is_ti_cowl);
	} else if (fabric > 0.5) {
		tint = tint * 0.85 + vec3(0.006, 0.008, 0.012);
	} else if (alloy > 0.5) {
		// Machined dark gunmetal, satin titanium, chrome rods, and rich heroic 24K gold accents
		float is_gold = smoothstep(0.10, 0.25, tint.r - tint.b);
		vec3 cool_alloy = tint * 0.68 + vec3(0.014, 0.018, 0.025);
		vec3 warm_gold = mix(tint * 0.92, gold_accent * 0.96, 0.60);
		tint = mix(cool_alloy, warm_gold, is_gold);
	} else if (glass > 0.5) {
		// Deep smoked obsidian-sapphire anti-reflective sniper optic glass (not flat opaque blue!)
		vec3 sapph_deep = vec3(0.010, 0.022, 0.048);
		vec3 sapph_coat = mix(core_color_b, core_color_a, 0.45 + 0.35 * sin(TIME * 1.4));
		float lens_rim = pow(1.0 - ndv, 2.4);
		tint = mix(sapph_deep, sapph_coat * 0.48, 0.08 + 0.72 * lens_rim);
		holo_emission = sapph_coat * (0.04 + 0.52 * lens_rim);
	} else {
		tint = tint * 0.78 + vec3(0.012, 0.015, 0.020);
	}

	// Panel groove occlusion + sharp chamfered metallic rim highlights
	tint *= 1.0 - groove * 0.68 + lip * 0.20;
	vec3 chamfer_tint = mix(vec3(0.32, 0.42, 0.54), core_color_a * 0.45 + vec3(0.32), 0.32);
	tint = mix(tint, max(tint * 1.28, chamfer_tint), chamfer_hi * (0.22 + 0.18 * (alloy + is_ti_cowl)));

	float fabric_mod = 1.0 + kevlar_lod * (kw.y * 0.20 - (1.0 - kw.x) * 0.16);
	float metal_mod = 1.0 + (alloy + is_ti_cowl * 0.8) * brush * 0.072;
	ALBEDO = tint * mix(metal_mod, fabric_mod, fabric);

	// Calibrated PBR metallic & roughness channels for titanium/obsidian/carbon/sapphire
	float met = 0.26 * is_obsidian
		+ 0.82 * is_ti_cowl
		+ 0.90 * alloy
		+ 0.14 * glass
		+ 0.18 * is_emissive
		+ 0.14 * neutral_plate
		+ chamfer_hi * 0.20 * is_obsidian;
	METALLIC = clamp(met * (1.0 - fabric), 0.0, 0.96);

	float rough_obs = 0.48 - hex_wire * 0.08;
	float rough_ti = 0.28 + brush * 0.042;
	float rough_fab = 0.80 + kevlar_lod * ((1.0 - kw.y) * 0.10 - kw.x * 0.04);
	float rough_alloy = 0.28 + brush * 0.048;
	float rough = rough_obs * is_obsidian
		+ rough_ti * is_ti_cowl
		+ rough_fab * fabric
		+ rough_alloy * alloy
		+ 0.10 * glass
		+ 0.12 * is_emissive
		+ 0.52 * neutral_plate;
	ROUGHNESS = clamp(rough + groove * 0.20 - lip * 0.06 - chamfer_hi * 0.10, 0.04, 0.92);

	SPECULAR = 0.42 * is_obsidian + 0.58 * is_ti_cowl + 0.20 * fabric + 0.64 * alloy + 0.94 * glass + 0.55 * is_emissive + 0.36 * neutral_plate;

	float cc = (0.08 * is_obsidian + 0.18 * is_ti_cowl + 0.16 * alloy + 0.98 * glass + 0.85 * is_emissive) * (1.0 - groove) * (1.0 - fabric);
	CLEARCOAT = cc;
	CLEARCOAT_ROUGHNESS = mix(0.24, 0.03, clamp(glass + is_emissive, 0.0, 1.0));

	// Forward+ Reverse-Z Screen-Space Silhouette Rim Separation (cool cyan edge catchlight)
	float cur_depth = max(-VERTEX.z, 0.05);
	float rim_px = clamp(2.0 / max(cur_depth * 0.22, 0.75), 1.0, 2.2);
	vec2 probe_uv = rim_probe(SCREEN_UV, geo_n, rim_px, VIEWPORT_SIZE);
	float neighbor_depth = sample_linear_depth(probe_uv, INV_PROJECTION_MATRIX, cur_depth);
	float ss_edge = rim_edge(cur_depth, neighbor_depth, 0.06, 0.30);
	float ss_rim = ss_edge * pow(1.0 - ndv, 1.8);

	vec3 world_n = safe_normalize((INV_VIEW_MATRIX * vec4(geo_n, 0.0)).xyz);
	float sky_bias = smoothstep(-0.35, 0.75, world_n.y);
	vec3 rim_tint = mix(vec3(0.45, 0.74, 0.98), core_color_a, 0.52);
	float rim_energy = (ss_rim * 0.18 + fresnel * (0.018 + 0.030 * sky_bias)) * (1.0 - fabric * 0.60);

	EMISSION = base_emission + soft_peak(holo_emission, 0.42, 0.35) * (1.0 - is_emissive) + rim_tint * rim_energy * (1.0 - is_emissive);
}
