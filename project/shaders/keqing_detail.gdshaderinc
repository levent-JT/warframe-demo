// Keqing-specific dye and brocade, on top of the shared atlas sampler.
// Modulate painted locks in texture space. The taper follows the actual
// rest height, so that the ends keep their color when lifted by a gust.
vec3 lock_color(vec3 color, vec2 uv, vec2 width_uv, float height, float metal) {
	float u = uv.x + 0.0025 * sin(uv.y * 32.0 + uv.x * 54.0);
	float width_u = width_uv.x * 1.14 + width_uv.y * 0.08;
	float coarse = thread_wave(u * 930.0 + 2.4 * sin(142.0 * u), width_u * 1271.0);
	float fine = thread_wave(u * 2180.0 + sin(375.0 * u), width_u * 2555.0);
	float tip = 1.0 - smoothstep(0.86, 1.38, height);
	vec3 dye = mix(vec3(0.98, 0.965, 1.015), vec3(0.87, 0.89, 1.08), tip);
	dye *= 1.0 + (0.017 * coarse + 0.022 * fine) * mix(0.55, 1.0, tip);
	return color * mix(dye, vec3(1.0), smoothstep(0.1, 0.45, metal));
}

// Small lozenges woven into the violet panels. Fade the fine pattern
// before it reaches a single pixel and leave gold trim and skin untouched.
vec3 silk_pattern(vec3 color, vec2 phase, vec2 width_rad, float cloth) {
	float violet = smoothstep(0.015, 0.09, color.b - color.r) * (1.0 - smoothstep(0.15, 0.58, color.r));
	float visible_weight = 1.0 - smoothstep(0.65, 2.6, max(width_rad.x, width_rad.y));
	vec2 cell = abs(fract(phase * 0.025) - 0.5);
	float edge = abs(cell.x + cell.y - 0.5);
	float motif = 1.0 - smoothstep(0.008, 0.066, edge);
	return color * (1.0 + (motif - 0.14) * 0.078 * violet * visible_weight * cloth);
}
