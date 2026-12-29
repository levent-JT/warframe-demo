shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform float fx_prog = 0.0;
instance uniform float fx_fade = 1.0;
instance uniform float fx_gold_mix = 0.3;

void fragment() {
	float rad = clamp(UV.y, 0.0, 1.0);
	float ang = UV.x * 6.2831853;

	// Crisp razor-thin pneumatic wavefront rim + sheer aerodynamic wake (bloom-safe cyan-gold)
	float outer_rim = smoothstep(0.68, 0.88, rad) * (1.0 - smoothstep(0.90, 1.0, rad));
	float inner_wake = smoothstep(0.08, 0.72, rad) * (1.0 - smoothstep(0.76, 0.96, rad)) * 0.24;
	float mach_arcs = 0.65 + 0.35 * sin(ang * 6.0 + fx_prog * 9.0) * cos(ang * 2.0 - fx_prog * 5.0);
	float wipe = smoothstep(fx_prog * 0.72 - 0.14, fx_prog * 0.72 + 0.20, rad);

	// Saturated aerodynamic cyan-blue with crisp golden leading spark (never washes to white foam)
	float flash = exp(-fx_prog * 7.2);
	vec3 cyan_wave = vec3(0.14, 1.25, 1.85);
	vec3 gold_wave = vec3(1.95, 1.38, 0.42);
	vec3 core_flash = vec3(2.15, 1.95, 1.45);

	vec3 col = mix(cyan_wave, gold_wave, clamp(fx_gold_mix * 0.65 + (1.0 - rad) * 0.28, 0.0, 1.0));
	col = mix(col, core_flash, clamp(flash * 0.68 + outer_rim * 0.24, 0.0, 1.0));
	ALBEDO = col;

	float body = (outer_rim * 1.05 + inner_wake) * mach_arcs * wipe;
	ALPHA = clamp(body * fx_fade * 0.58, 0.0, 1.0);
}
