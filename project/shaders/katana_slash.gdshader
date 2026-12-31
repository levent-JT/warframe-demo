shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// AAA Tapered Cyber-Tactical Katana Energy Slash Shader (Godot 4.4 Forward Mobile).
// Designed for a sculpted crescent ribbon mesh (UV.x = arc sweep 0..1, UV.y = inner->outer edge 0..1).

uniform vec4 slash_color : source_color = vec4(0.18, 0.88, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 0.99, 1.0, 1.0);
uniform float slash_progress : hint_range(0.0, 1.0) = 0.5;
uniform float slash_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float emission_boost : hint_range(1.0, 8.0) = 3.4;
uniform float flip_dir : hint_range(-1.0, 1.0) = 1.0;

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

void fragment() {
	float u = flip_dir >= 0.0 ? UV.x : (1.0 - UV.x);
	float v = UV.y;

	// Dynamic crescent sweep window moving rapidly along the arc!
	float head = mix(0.24, 1.18, slash_progress);
	float tail = mix(-0.42, 0.78, slash_progress);
	float head_mask = 1.0 - smoothstep(head - 0.14, head + 0.02, u);
	float tail_mask = smoothstep(tail, tail + 0.36, u);
	float end_taper = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.88, 1.0, u));
	float arc_mask = head_mask * tail_mask * end_taper;

	// High-velocity streaked energy plasma noise flowing along arc sweep
	float n1 = vnoise(vec2(u * 9.0 - slash_progress * 4.5, v * 5.0));
	float n2 = vnoise(vec2(u * 22.0 - slash_progress * 9.0, v * 10.0 + 3.1));
	float streaks = n1 * 0.65 + n2 * 0.35;

	// Razor-sharp outer cutting edge + tapered wispy inner wake
	float edge_core = smoothstep(0.76, 0.94, v) * (1.0 - smoothstep(0.95, 1.0, v));
	float body_fade = smoothstep(0.04 + (1.0 - streaks) * 0.34, 0.88, v) * (1.0 - smoothstep(0.94, 1.0, v));
	float spark_lines = smoothstep(0.68, 0.88, streaks) * smoothstep(0.18, 0.75, v) * 0.55;

	float intensity = clamp(edge_core * 1.35 + body_fade * (0.55 + streaks * 0.55) + spark_lines, 0.0, 1.0);
	float alpha = clamp(intensity * arc_mask * slash_alpha, 0.0, 1.0);

	vec3 col = mix(slash_color.rgb, core_color.rgb, clamp(edge_core * 0.92 + spark_lines * 0.45, 0.0, 1.0));
	ALBEDO = col * (1.0 + (emission_boost - 1.0) * (edge_core * 0.75 + 0.25));
	ALPHA = alpha * slash_color.a;
}
