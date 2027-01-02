shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

// True Collimated Parallax EOTech EXPS3 Holographic Sight Shader (Godot 4.4 Forward+).
// Composites cleanly over a transparent_bg Viewmodel SubViewport (BG_COLOR = transparent black)
// with crystal-clear anti-reflective glass and zero milky haze in ADS.

uniform vec4 reticle_color : source_color = vec4(0.96, 0.16, 0.28, 1.0);
uniform int reticle_style = 0;
uniform float mark_scale = 1.0;
uniform sampler2D mark_texture : filter_linear_mipmap, repeat_disable;
uniform float reticle_intensity : hint_range(0.5, 6.0) = 3.2;
uniform vec4 glass_tint : source_color = vec4(0.04, 0.14, 0.16, 1.0);
uniform float glass_opacity : hint_range(0.0, 0.35) = 0.008;
uniform float virtual_depth : hint_range(0.10, 0.60) = 0.31;
uniform float parallax_strength : hint_range(0.0, 1.0) = 0.92;
uniform float ring_radius : hint_range(0.002, 0.012) = 0.0048;
uniform float ring_thickness : hint_range(0.0002, 0.002) = 0.00024;
uniform float dot_radius : hint_range(0.0002, 0.002) = 0.00042;

varying vec2 v_local_xy;
varying vec3 v_view_local;

#include "npr_math.gdshaderinc"

float sdf_coverage(float d, float width) {
	float aa = max(0.000025, 0.55 * width);
	return inv_smoothstep(-aa, aa, d);
}

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0000001), 0.0, 1.0);
	return length(pa - ba * h);
}

void vertex() {
	v_local_xy = VERTEX.xy;
	vec3 cam_world = INV_VIEW_MATRIX[3].xyz;
	vec3 cam_obj = (inverse(MODEL_MATRIX) * vec4(cam_world, 1.0)).xyz;
	v_view_local = cam_obj - VERTEX;
}

void fragment() {
	vec3 vdir = safe_normalize(v_view_local);

	// Smoothly gate projection when viewing from steep oblique angles (real holographic waveguide behavior)
	float view_gate = smoothstep(0.22, 0.55, vdir.z);

	// True collimated optical projection: reticle stays locked to the optic -Z barrel axis
	vec2 collimated_xy = (-vdir.xy / max(vdir.z, 0.16)) * virtual_depth;
	vec2 p = mix(v_local_xy, collimated_xy, parallax_strength) / mark_scale;

	// Rounded rectangular window clip mask so reticle never bleeds into hood edges
	float win_dist = sd_box(v_local_xy - vec2(0.0, 0.0005), vec2(0.0176, 0.0156)) - 0.0022;
	float window_mask = 1.0 - smoothstep(-0.0010, 0.0005, win_dist);

	// OpticRegistry.SHAPES controls the dispatch. All marks use the same optical axis.
	float r = length(p);
	float d_dot = r - dot_radius;
	float sdf = d_dot;
	float ret_core = sdf_coverage(d_dot, fwidth(d_dot));

	if (reticle_style == 0) {
		// Panoramic Red Dot: pure crisp 2-MOA dot
		float d_pan = r - (dot_radius * 1.15);
		sdf = d_pan;
		ret_core = sdf_coverage(d_pan, fwidth(d_pan));
	} else if (reticle_style == 1) {
		// Holo II (EXPS3): 65-MOA ring + 4 cardinal ticks + 1-MOA center dot + lower drop dot
		float d_bdrop = length(p - vec2(0.0, -0.0022)) - (dot_radius * 0.56);
		float d_ring = abs(r - ring_radius) - ring_thickness;
		float tick_half_w = ring_thickness * 0.85;
		float tick_inner = ring_radius - 0.0011;
		float tick_outer = ring_radius + 0.0010;
		float tick_mid = (tick_inner + tick_outer) * 0.5;
		float tick_half_l = (tick_outer - tick_inner) * 0.5;
		float d_tick_v = sd_box(vec2(p.x, abs(p.y) - tick_mid), vec2(tick_half_w, tick_half_l));
		float d_tick_h = sd_box(vec2(abs(p.x) - tick_mid, p.y), vec2(tick_half_l, tick_half_w));
		float d_ticks = min(d_tick_v, d_tick_h);
		sdf = min(min(d_dot, d_bdrop), min(d_ring, d_ticks));
		float dots = max(sdf_coverage(d_dot, fwidth(d_dot)), sdf_coverage(d_bdrop, fwidth(d_bdrop)));
		float ticks = max(sdf_coverage(d_tick_v, fwidth(d_tick_v)), sdf_coverage(d_tick_h, fwidth(d_tick_h)));
		float ring = sdf_coverage(d_ring, fwidth(d_ring));
		ret_core = max(dots, max(ticks, ring));
	} else if (reticle_style == 2) {
		// Osight Micro Reflex: crisp green center dot + compact side arc brackets + micro drop-V
		float br_r = ring_radius * 0.68;
		float d_arc = abs(r - br_r) - ring_thickness * 0.90;
		float ang_mask = step(abs(p.y), abs(p.x) * 0.42);
		float d_side = mix(1.0, d_arc, ang_mask);
		float d_vl = sd_segment(p, vec2(0.0, -0.0019), vec2(-0.0013, -0.0031)) - ring_thickness * 0.82;
		float d_vr = sd_segment(p, vec2(0.0, -0.0019), vec2(0.0013, -0.0031)) - ring_thickness * 0.82;
		float d_v = min(d_vl, d_vr);
		sdf = min(d_dot, min(d_side, d_v));
		float c_dot = sdf_coverage(d_dot, fwidth(d_dot));
		float c_side = sdf_coverage(d_arc, fwidth(d_arc)) * ang_mask;
		float c_v = max(sdf_coverage(d_vl, fwidth(d_vl)), sdf_coverage(d_vr, fwidth(d_vr)));
		ret_core = max(c_dot, max(c_side * 0.82, c_v * 0.85));
	} else if (reticle_style == 3) {
		// Cobra Collimator: inverted-V chevron at center + left/right horizontal stadia bars
		float d_cl = sd_segment(p, vec2(0.0, 0.0), vec2(-0.0020, -0.0020)) - ring_thickness * 0.95;
		float d_cr = sd_segment(p, vec2(0.0, 0.0), vec2(0.0020, -0.0020)) - ring_thickness * 0.95;
		float d_bar = sd_box(vec2(abs(p.x) - 0.0044, p.y), vec2(0.0015, ring_thickness * 0.90));
		sdf = min(d_dot, min(min(d_cl, d_cr), d_bar));
		float c_ch = max(sdf_coverage(d_cl, fwidth(d_cl)), sdf_coverage(d_cr, fwidth(d_cr)));
		float c_bar = sdf_coverage(d_bar, fwidth(d_bar));
		ret_core = max(sdf_coverage(d_dot, fwidth(d_dot)), max(c_ch, c_bar));
	} else if (reticle_style == 4) {
		vec2 q = vec2(max(abs(p.x), abs(p.y)), min(abs(p.x), abs(p.y)));
		float d_cross = sd_box(q - vec2(0.0036, 0.0), vec2(0.0022, ring_thickness));
		sdf = min(d_dot, d_cross);
		ret_core = max(ret_core, sdf_coverage(d_cross, fwidth(d_cross)));
	} else if (reticle_style == 5) {
		vec2 q = vec2(max(abs(p.x), abs(p.y)), min(abs(p.x), abs(p.y)));
		float d_diamond = sd_segment(q, vec2(0.0048, 0.0), vec2(0.00295, 0.00185)) - ring_thickness;
		sdf = min(d_dot, d_diamond);
		ret_core = max(ret_core, sdf_coverage(d_diamond, fwidth(d_diamond)));
	} else {
		// Bound the image to the centre of the glass. Never displace the aiming dot.
		vec2 uv = p * vec2(1.0, -1.0) / 0.0116 + vec2(0.5);
		float ink = texture(mark_texture, uv).a;
		ret_core = max(ret_core, ink * step(max(abs(p.x), abs(p.y)), 0.0058));
	}
	float aa = max(fwidth(sdf), 0.000055);
	float ret_halo = exp(-max(sdf, 0.0) * 1200.0) * 0.22 + exp(-max(sdf, 0.0) * 380.0) * 0.045;
	float grain_gate = smoothstep(0.62, 0.88, r / max(ring_radius, 0.0001))
		* inv_smoothstep(0.7, 3.0, length(fwidth(p)) * 2800.0);
	float speckle = 1.0 + 0.025 * grain_gate * sin(p.x * 2800.0 + TIME * 1.6) * cos(p.y * 2800.0 - TIME);
	float ret_alpha = clamp((ret_core + ret_halo * 0.54) * speckle, 0.0, 1.0) * view_gate * window_mask;
	// The transparent weapon viewport cannot sample the arena. Composite a dark underlay.
	float ret_contrast = inv_smoothstep(aa * 0.28, aa * 1.95, sdf) * 0.38 * view_gate * window_mask;

	// --- Crystal-Clear Anti-Reflective (AR) Optical Glass Coating ---
	// Center window stays 99.2% clear; subtle emerald-cyan Fresnel tint only near outer bevel edges
	float fresnel = pow(1.0 - clamp(abs(vdir.z), 0.0, 1.0), 2.8);
	float edge_zone = smoothstep(-0.0044, 0.0002, win_dist);
	float edge_bevel = smoothstep(-0.0020, 0.0004, win_dist) * 0.060;
	float diag = v_local_xy.x * 0.72 + v_local_xy.y * 0.69 + vdir.x * 0.015;
	float rim_glint = (exp(-npr_sq((diag - 0.008) * 95.0)) * 0.020 + exp(-npr_sq((diag + 0.011) * 145.0)) * 0.012) * edge_zone;
	float g_alpha = clamp(glass_opacity + fresnel * 0.055 * edge_zone + rim_glint + edge_bevel, 0.0, 0.16);

	vec3 ar_emerald = vec3(0.05, 0.44, 0.42);
	vec3 g_col = glass_tint.rgb * 0.50 + ar_emerald * (fresnel * 0.65 * edge_zone + edge_bevel * 1.25 + rim_glint * 4.5);

	// Pure deeply saturated holographic waveguide emission (crisp against sunlit concrete)
	vec3 ret_hot = mix(reticle_color.rgb, vec3(1.0, 0.92, 0.92), 0.06);
	vec3 ret_col = mix(reticle_color.rgb * 1.15, ret_hot, ret_core) * reticle_intensity;

	float base_alpha = clamp(g_alpha + ret_contrast, 0.0, 0.44);
	vec3 base_col = mix(g_col, vec3(0.03, 0.01, 0.02), clamp(ret_contrast / max(base_alpha, 0.001), 0.0, 0.85));
	float out_alpha = ret_alpha + base_alpha * (1.0 - ret_alpha);
	float ret_weight = clamp(ret_alpha / max(out_alpha, 0.0005), 0.0, 1.0);
	ALBEDO = mix(base_col, ret_col, ret_weight);
	ALPHA = out_alpha;
}
