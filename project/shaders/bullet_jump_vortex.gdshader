shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform float fx_prog = 0.0;
instance uniform float fx_fade = 1.0;
instance uniform float fx_gold_mix = 0.4;

void fragment() {
	float along = clamp(UV.y, 0.0, 1.0);
	float cross_sin = max(sin(clamp(UV.x, 0.0, 1.0) * 3.14159265), 0.0);
	float cross_core = cross_sin * sqrt(cross_sin);
	float tip_taper = smoothstep(0.0, 0.14, along) * (1.0 - smoothstep(0.82, 1.0, along));

	// Directional corkscrew surge from wake tail (0.0) to forward launch tip (1.0)
	float travel = fx_prog * 1.38;
	float wave_front = 1.0 - smoothstep(travel + 0.08, travel + 0.34, along);
	float wake_clear = smoothstep(travel - 0.88, travel - 0.16, along);

	float flash = exp(-fx_prog * 5.8);
	float hot_lead = smoothstep(0.42, 0.94, along) * (0.36 + 0.64 * flash);
	vec3 aero_cyan = vec3(0.14, 1.28, 1.92);
	vec3 aero_gold = vec3(2.05, 1.46, 0.48);
	vec3 col = mix(aero_cyan, aero_gold, clamp(fx_gold_mix * 0.50 + hot_lead * 0.65, 0.0, 1.0));
	col = mix(col, vec3(2.25, 2.05, 1.55), clamp(cross_core * flash * 0.45, 0.0, 1.0));
	ALBEDO = col;

	float alpha = cross_core * tip_taper * wave_front * wake_clear * fx_fade * 0.64;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
