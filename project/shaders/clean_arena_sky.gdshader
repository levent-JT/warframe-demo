shader_type sky;

// Gen-2 Clean Stylized Modern Arena Sky (THE FINALS Skyway Stadium x Fortnite Daylight)
// Crisp cerulean zenith -> luminous sky blue -> airy sunlit horizon + glowing sun disc
// + sculpted sunlit cumulus clouds with sky-blue undersides. Forward Mobile optimized.

uniform vec3 zenith_color : source_color = vec3(0.169, 0.478, 0.894);       // #2B7AE4
uniform vec3 mid_sky_color : source_color = vec3(0.475, 0.753, 1.000);      // #79C0FF
uniform vec3 horizon_color : source_color = vec3(0.918, 0.961, 1.000);      // #EAF5FF
uniform vec3 ground_bounce_color : source_color = vec3(0.735, 0.808, 0.886);
uniform vec3 sun_color : source_color = vec3(1.000, 0.972, 0.910);
uniform vec3 cloud_lit_color : source_color = vec3(1.000, 0.996, 0.988);
uniform vec3 cloud_shade_color : source_color = vec3(0.700, 0.835, 0.975);
uniform float indirect_gain : hint_range(0.6, 1.2) = 0.94;
uniform float sky_energy : hint_range(0.5, 2.0) = 1.06;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.48;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float cloud_fbm(vec2 p) {
	float v = 0.0;
	v += 0.56 * vnoise(p);
	p = p * 2.07 + vec2(17.3, 9.1);
	v += 0.29 * vnoise(p);
	p = p * 2.11 + vec2(5.7, 23.4);
	v += 0.15 * vnoise(p);
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sun_dir = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(0.437, 0.669, 0.601));

	// 1. Clean azure daylight sky gradient + bright airy sky-bounce lower hemisphere
	vec3 col;
	if (dir.y >= 0.0) {
		float h = clamp(dir.y, 0.0, 1.0);
		vec3 lower = mix(horizon_color, mid_sky_color, smoothstep(0.0, 0.28, h));
		col = mix(lower, zenith_color, smoothstep(0.22, 0.86, h));
	} else {
		col = mix(horizon_color, ground_bounce_color, smoothstep(0.0, 0.26, -dir.y));
	}

	// 2. Warm sunlit atmospheric scattering halo + crisp solar disc
	float sun_cos = max(dot(dir, sun_dir), 0.0);
	float above_horizon = smoothstep(-0.02, 0.05, dir.y);
	col += sun_color * pow(sun_cos, 7.0) * 0.14 * above_horizon;
	col += sun_color * pow(sun_cos, 96.0) * 0.52 * above_horizon;

	// 3. Clean stylized high-altitude cumulus clouds (crisp sunlit tops, airy blue undersides)
	if (dir.y > 0.015) {
		vec2 dome_uv = dir.xz / (dir.y + 0.28);
		vec2 drift = vec2(0.08, 0.04);

		// Primary sculpted cumulus layer
		vec2 p1 = dome_uv * 0.42 + drift;
		float n1 = cloud_fbm(p1);
		float thresh = mix(0.68, 0.46, cloud_coverage);
		float mask1 = smoothstep(thresh, thresh + 0.20, n1);

		// Directional sunward self-shading for crisp Fortnite/Finals cloud volume
		vec2 sun_off = normalize(sun_dir.xz + vec2(0.0001)) * 0.16;
		float n1_sun = cloud_fbm(p1 + sun_off);
		float lit_amt = clamp(0.62 + (n1 - n1_sun) * 2.4 + pow(sun_cos, 4.0) * 0.32, 0.0, 1.0);
		vec3 c_col = mix(cloud_shade_color, cloud_lit_color, smoothstep(0.18, 0.88, lit_amt));
		c_col += sun_color * pow(sun_cos, 14.0) * 0.18;

		// Soft high-altitude wispy second layer
		float n2 = cloud_fbm(dome_uv * 0.92 - drift * 1.4 + vec2(31.4, 12.8));
		float mask2 = smoothstep(0.64, 0.84, n2) * 0.32;

		// Fade clouds cleanly near horizon so the skyline stays airy and unobstructed
		float elev_fade = smoothstep(0.02, 0.20, dir.y) * (1.0 - smoothstep(0.84, 1.0, dir.y) * 0.25);
		float total_mask = clamp((mask1 * 0.90 + mask2) * elev_fade, 0.0, 0.94);
		col = mix(col, c_col, total_mask);
	}

	// Crisp glowing solar disc rendered cleanly on top
	float sun_disc = smoothstep(0.9990, 0.9996, sun_cos) * above_horizon;
	if (AT_CUBEMAP_PASS) {
		// The directional light already supplies direct solar energy.
		float peak = max(col.r, max(col.g, col.b));
		float shoulder = 1.0 + 0.42 * max(peak - 0.90, 0.0);
		COLOR = col * (sky_energy * indirect_gain / shoulder);
	} else {
		COLOR = (col + sun_color * sun_disc * 4.2) * sky_energy;
	}
}
