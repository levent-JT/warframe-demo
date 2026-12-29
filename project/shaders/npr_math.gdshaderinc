vec3 safe_normalize(vec3 v) {
	return v * inversesqrt(max(dot(v, v), 1e-8));
}

float npr_sq(float x) { return x * x; }

float inv_smoothstep(float lo, float hi, float x) {
	return 1.0 - smoothstep(lo, max(hi, lo + 1e-6 * max(1.0, abs(lo))), x);
}

// Preserve hue and the linear toe. The peak approaches knee + shoulder.
vec3 soft_peak(vec3 rgb, float knee, float shoulder) {
	float peak = max(rgb.r, max(rgb.g, rgb.b));
	float excess = max(peak - knee, 0.0);
	return rgb * (1.0 - (excess / max(peak, 0.00001)) * (excess / (shoulder + excess)));
}

vec3 head_axis(vec4 rotation, vec3 axis) {
	vec3 t = 2.0 * cross(rotation.xyz, axis);
	return axis + rotation.w * t + cross(rotation.xyz, t);
}
