vec3 outline_normal(vec3 normal_in, vec3 tangent_in, vec3 bitangent_in, vec3 packed_n) {
	vec3 n = safe_normalize(normal_in);
	if (dot(packed_n, packed_n) > 0.001 && dot(tangent_in, tangent_in) > 0.001 && dot(bitangent_in, bitangent_in) > 0.001) {
		vec3 local = 2.0 * packed_n - 1.0;
		vec3 decoded = safe_normalize(tangent_in) * local.x + safe_normalize(bitangent_in) * local.y + n * local.z;
		if (dot(decoded, decoded) > 0.001) n = safe_normalize(decoded);
	}
	return n;
}

float ink_width(float z_eye, mat4 proj, float height, float weight, vec4 curve, vec2 pixels) {
	bool ortho = abs(proj[3][3] - 1.0) < 0.001;
	float focal = max(abs(proj[1][1]), 0.0001);
	float depth = max(abs(z_eye), 0.001);
	float k = clamp((depth * 2.414 / focal - curve.x) / max(curve.y - curve.x, 0.001), 0.0, 1.0);
	float art = ortho ? clamp(0.11 / focal, 0.055, 0.16) : mix(curve.z, curve.w, k);
	float unit = 2.0 * (ortho ? 1.0 : depth) / (max(height, 1.0) * focal);
	return weight <= 0.0 ? 0.0 : clamp(0.01 * art * weight, pixels.x * unit, pixels.y * unit);
}
