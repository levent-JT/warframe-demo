// Gradients are evaluated by fragment() on the original, unperturbed fields.
float cloth_curve(vec3 dx, vec3 dy, vec3 nx, vec3 ny, float scale) {
	float kx = dot(nx, dx) / max(dot(dx, dx), 1e-6);
	float ky = dot(ny, dy) / max(dot(dy, dy), 1e-6);
	return clamp((kx + ky) * scale, -1.0, 1.0);
}

vec2 fold_weights(float k) {
	return vec2(smoothstep(0.09, 0.78, -k), smoothstep(0.14, 0.84, k));
}

float satin_lobe(float nh, float k, float power) {
	vec2 folds = fold_weights(k);
	float exponent = power * (1.0 + 0.58 * folds.y - 0.24 * folds.x);
	return pow(clamp(nh, 0.0, 1.0), exponent) * (1.0 + 0.56 * folds.y - 0.42 * folds.x);
}

// Dual-lobe grazing velvet/satin Fresnel sheen accentuated along live convex silk ridges!
float velvet_sheen(float ndotv, float ndotl, float k) {
	vec2 folds = fold_weights(k);
	float grazing = pow(clamp(1.0 - ndotv, 0.0, 1.0), 2.7);
	float wrap = smoothstep(-0.18, 0.62, ndotl);
	return grazing * wrap * (0.85 + 0.55 * folds.y - 0.35 * folds.x);
}

float thread_wave(float phase, float footprint) {
	return cos(phase) * inv_smoothstep(0.85, 3.1, footprint);
}

vec3 fold_cloth_normal(vec3 n, vec3 dx, vec3 dy, vec3 shift_dx, vec3 shift_dy) {
	vec3 a = cross(dx - shift_dx, dy - shift_dy);
	vec3 b = cross(dx, dy);
	float area = dot(a, a) * dot(b, b);
	if (area < 1.0e-32) {
		return n;
	}
	float inv = inversesqrt(area);
	vec3 axis = cross(a, b) * inv;
	float cosine = clamp(dot(a, b) * inv, -1.0, 1.0);
	vec3 swing = cross(axis, n);
	return safe_normalize(n + 0.82 * smoothstep(-0.15, 0.38, cosine) *
		(swing + cross(axis, swing) / max(0.25, 1.0 + cosine)));
}
