shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

// Honkai: Star Rail / Zenless Zone Zero Luxury Luminous Character Showcase Studio.
// Reverse-Z far plane; camera selects layer 4 (this cyclorama + local hero rig).
#include "npr_math.gdshaderinc"
uniform vec3 accent : source_color;
uniform vec2 center;
uniform vec4 soles;
uniform float framing;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.00001, 1.0);
}

float band(float x, float thickness, float footprint) {
	float aa = max(0.00022, 0.85 * footprint);
	return 1.0 - smoothstep(thickness - aa, thickness + aa, abs(x));
}

void fragment() {
	float aspect = VIEWPORT_SIZE.x / max(VIEWPORT_SIZE.y, 1.0);
	vec2 uv = SCREEN_UV;
	uv.x *= aspect;

	// Centered portrait framing space around character torso
	vec2 local = uv - vec2(center.x, 0.455);
	float radial = length(local * vec2(1.06, 0.90));

	// Harmonious cool-studio + hero-accent tint
	vec3 studio_ice = vec3(0.26, 0.46, 0.68);
	vec3 tint = mix(studio_ice, accent, 0.58);
	vec3 soft_tint = mix(vec3(0.76, 0.84, 0.95), accent, 0.34);

	// 1. Luxury Luminous Studio Cyclorama Backdrop (deep indigo-slate corners -> radiant studio dome)
	float vert_grad = inv_smoothstep(-0.05, 1.05, uv.y);
	vec3 deep_edge = vec3(0.022, 0.032, 0.054) + tint * 0.028;
	vec3 upper_glow = vec3(0.052, 0.072, 0.112) + tint * 0.052;
	vec3 backdrop = mix(deep_edge, upper_glow, vert_grad);

	// Radiant center studio key halo behind character (delicately accent-tinted!)
	float key_halo = exp(-3.4 * radial * radial);
	float key_core = exp(-9.2 * radial * radial);
	backdrop += (vec3(0.165, 0.195, 0.245) + soft_tint * 0.095) * key_halo;
	backdrop += (vec3(0.085, 0.098, 0.125) + tint * 0.088) * key_core;

	// Upper-right key softbox bounce & upper-left cool rim ambient lift
	float key_softbox = exp(-4.2 * dot(local - vec2(0.24, -0.34), local - vec2(0.24, -0.34)));
	float rim_softbox = exp(-5.0 * dot(local - vec2(-0.34, -0.24), local - vec2(-0.34, -0.24)));
	backdrop += vec3(0.115, 0.110, 0.104) * key_softbox;
	backdrop += tint * 0.082 * rim_softbox;

	// 2. Architectural Geometric Diagonal Light Shafts (aligned with 3/4 studio key angle)
	float diag = local.x * 0.84 + local.y * 0.54;
	float shaft_fade = inv_smoothstep(-0.38, 0.54, local.y) * (1.0 - smoothstep(0.18, 0.92, abs(local.x)));
	float shaft_a = exp(-npr_sq((diag - 0.18) / 0.115));
	float shaft_b = exp(-npr_sq((diag + 0.19) / 0.078)) * 0.72;
	float shaft_c = (1.0 - smoothstep(0.002, 0.018, abs(diag - 0.025))) * 0.26;
	vec3 shaft_col = mix(vec3(0.46, 0.56, 0.70), soft_tint, 0.45);
	backdrop += shaft_col * (shaft_a * 0.115 + shaft_b * 0.082 + shaft_c * 0.11) * shaft_fade;

	// Subtle HSR-inspired architectural studio cyclorama sweep & orbital halo ring behind silhouette
	float cyclorama_sweep = inv_smoothstep(-0.10, 0.16, uv.y - (center.y - 0.018));
	backdrop = mix(backdrop * 0.82 + vec3(0.012, 0.017, 0.028), backdrop, cyclorama_sweep);
	backdrop += soft_tint * 0.048 * exp(-npr_sq((uv.y - (center.y - 0.014)) / 0.045));

	float orbit_r = length((local - vec2(0.0, -0.055)) * vec2(1.0, 1.0));
	float orbit_arc = smoothstep(-0.35, 0.45, -local.y + local.x * 0.45);
	backdrop += soft_tint * 0.11 * band(orbit_r - 0.365, 0.0014, fwidth(orbit_r)) * orbit_arc;
	backdrop += tint * 0.065 * band(orbit_r - 0.405, 0.0009, fwidth(orbit_r)) * (1.0 - orbit_arc * 0.4);

	// Crisp minimal studio framing ruler ticks along the outer vertical edges
	float tick = abs(fract(local.y * 42.0) - 0.5);
	float margin = abs(local.x);
	float tick_mask = smoothstep(-0.18, -0.10, local.y) + step(0.0, local.x) * (1.0 - smoothstep(-0.18, -0.10, local.y));
	backdrop += 0.15 * tick_mask * tint * band(margin - 0.515, 0.007, fwidth(margin)) * band(tick, 0.024, fwidth(tick));
	backdrop += 0.24 * tick_mask * soft_tint * band(margin - 0.515, 0.015, fwidth(margin)) * band(abs(local.y) - 0.285, 0.0012, fwidth(abs(local.y)));

	// 3. Crisp Luxury Circular Turntable Pedestal
	vec2 deck = (uv - center) / max(framing, 0.001);
	deck.y *= 5.4;
	float radius = length(deck);
	float angle = atan(deck.y, abs(deck.x) < 1e-8 ? 1e-8 : deck.x);
	float pulse = 0.94 + 0.06 * sin(TIME * 1.4);

	// Brushed metallic-ceramic turntable disc catching key light from upper-right
	float disc_mask = 1.0 - smoothstep(0.366, 0.376, radius);
	float inner_disc = 1.0 - smoothstep(0.328, 0.336, radius);
	float floor_key = 0.62 + 0.38 * clamp(dot(deck / max(radius, 0.0001), normalize(vec2(0.62, -0.78))), -0.4, 1.0);
	float disc_pool = exp(-radius * radius * 6.2);
	vec3 pedestal_surface = (vec3(0.095, 0.118, 0.152) + soft_tint * 0.068) * floor_key;
	pedestal_surface += (vec3(0.085, 0.105, 0.135) + tint * 0.075) * disc_pool;
	backdrop = mix(backdrop, backdrop * 0.45 + pedestal_surface, disc_mask * 0.88);
	backdrop += vec3(0.026, 0.032, 0.044) * inner_disc * floor_key;

	// Outer turntable soft glow halo on studio floor
	float stage_bounce = exp(-npr_sq(max(radius - 0.36, 0.0) / 0.14)) * (1.0 - disc_mask * 0.5);
	backdrop += tint * 0.085 * stage_bounce;

	// Segmented glowing architectural rings & chamfered rim bevels
	float outer_rim = band(radius - 0.372, 0.0022, fwidth(radius));
	float seg_main = smoothstep(0.24, 0.38, abs(sin(angle * 4.0 + 0.3927)));
	float seg_sub = smoothstep(0.52, 0.66, abs(cos(angle * 2.0 - 0.35)));
	float glow_ring = band(radius - 0.350, 0.0026, fwidth(radius)) * seg_main;
	float inner_ring = band(radius - 0.222, 0.0014, fwidth(radius));
	float arc_accent = band(radius - 0.388, 0.0016, fwidth(radius)) * seg_sub;

	backdrop += soft_tint * 0.22 * outer_rim;
	backdrop += (tint * 0.52 + vec3(0.18)) * glow_ring * pulse;
	backdrop += tint * 0.26 * arc_accent;
	backdrop += soft_tint * 0.11 * inner_ring;

	// Fine radial degree ticks (64 fine + 8 major cardinal marks like a luxury dial)
	float fine_ticks = band(radius - 0.308, 0.0055, fwidth(radius)) * band(sin(angle * 64.0), 0.11, fwidth(sin(angle * 64.0)));
	float major_ticks = band(radius - 0.304, 0.0115, fwidth(radius)) * band(sin(angle * 8.0), 0.035, fwidth(sin(angle * 8.0)));
	backdrop += soft_tint * 0.16 * fine_ticks;
	backdrop += (tint * 0.34 + vec3(0.12)) * major_ticks;

	// 4. Grounded Studio Key-Direction Ambient Shadow & Dual Foot-Sole Contact Shadows
	vec2 shadow_dir_deck = deck - vec2(-0.045, 0.018);
	float body_ao = 0.26 * exp(-dot(shadow_dir_deck, shadow_dir_deck) * 11.5);
	vec2 heel_a = (uv - soles.xy) * vec2(8.8, 33.0) / max(framing, 0.001);
	vec2 heel_b = (uv - soles.zw) * vec2(8.8, 33.0) / max(framing, 0.001);
	float sole_a = exp(-dot(heel_a, heel_a) * 1.75);
	float sole_b = exp(-dot(heel_b, heel_b) * 1.75);
	float foot_contact = clamp(max(sole_a, sole_b) * 0.66 + min(sole_a, sole_b) * 0.14, 0.0, 0.74);
	backdrop *= clamp(1.0 - body_ao - foot_contact, 0.12, 1.0);

	// Gentle studio vignette to frame the showcase cleanly without muddying edges
	float vig = 1.0 - 0.14 * smoothstep(0.65, 1.28, radial);
	ALBEDO = backdrop * vig;
}
