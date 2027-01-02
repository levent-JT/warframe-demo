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

// Texture-space yarns follow skinning. Pass the raw, unfiltered UV derivatives
// from fragment() so cutouts, grazing angles and thin hems do not sparkle.
vec3 woven_normal(vec3 n, vec3 dx, vec3 dy, vec2 ux, vec2 uy, vec2 waves, float amount) {
	vec3 u = cross(dy, n);
	vec3 v = cross(n, dx);
	vec3 warp = u * ux.x + v * uy.x;
	vec3 weft = u * ux.y + v * uy.y;
	// Normalize in millimeters to retain precision on small projected facets.
	vec3 slope = safe_normalize(warp * 1000000.0) * waves.x
	           + safe_normalize(weft * 1000000.0) * waves.y;
	return safe_normalize(n + slope * sign(dot(dx, u)) * amount);
}

// The wide and narrow bands have separate pixel footprints.
float strand_fibres(vec2 uv, vec2 footprint) {
	float u = uv.x + 0.003 * sin(uv.y * 32.0 + uv.x * 41.0);
	float span = footprint.x * 1.13 + footprint.y * 0.10;
	return 0.56 * thread_wave(u * 1030.0 + 1.6 * sin(142.0 * u), span * 1260.0)
		 + 0.44 * thread_wave(u * 2190.0 + 0.7 * sin(354.0 * u), span * 2440.0);
}
