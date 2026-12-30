// Nine bilinear taps reconstruct a 4x4 Catmull-Rom neighborhood only under
// magnification. Keep the hardware mip/anisotropic result at grazing angles
// and keep the original coverage for every cutout.
vec3 portrait_color(sampler2D atlas, vec2 uv, vec3 base) {
	vec2 size_px = vec2(textureSize(atlas, 0));
	vec2 p = uv * size_px;
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float amount = 1.0 - smoothstep(0.55, 1.0, footprint);
	if (amount <= 0.0) return base;

	vec2 center = floor(p - 0.5) + 0.5;
	vec2 f = p - center;
	vec2 a = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 b = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 c = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 d = f * f * (0.5 * f - 0.5);
	vec2 mid = b + c;
	vec2 lo = (center - 1.0) / size_px;
	vec2 hi = (center + 2.0) / size_px;
	vec2 m = (center + c / mid) / size_px;
	vec3 row0 = textureLod(atlas, lo, 0.0).rgb * a.x
		+ textureLod(atlas, vec2(m.x, lo.y), 0.0).rgb * mid.x
		+ textureLod(atlas, vec2(hi.x, lo.y), 0.0).rgb * d.x;
	vec3 row1 = textureLod(atlas, vec2(lo.x, m.y), 0.0).rgb * a.x
		+ textureLod(atlas, m, 0.0).rgb * mid.x
		+ textureLod(atlas, vec2(hi.x, m.y), 0.0).rgb * d.x;
	vec3 row2 = textureLod(atlas, vec2(lo.x, hi.y), 0.0).rgb * a.x
		+ textureLod(atlas, vec2(m.x, hi.y), 0.0).rgb * mid.x
		+ textureLod(atlas, hi, 0.0).rgb * d.x;
	vec3 delta = row0 * a.y + row1 * mid.y + row2 * d.y - base;
	return max(vec3(0.0), base + amount * clamp(delta, vec3(-0.035), vec3(0.035)));
}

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
