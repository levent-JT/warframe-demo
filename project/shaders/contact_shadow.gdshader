shader_type spatial;
// Gen-2 Daylight Grounded Contact Shadow Decal for bright alabaster / light slate architectural floors.
// Soft cool sky-tinted ambient torso drop shadow + crisp twin heel-contact AO lobes tracking stride.
render_mode unshaded, depth_draw_never, blend_mix, cull_disabled;

uniform vec4 shadow_color : source_color = vec4(0.14, 0.20, 0.30, 1.0);
uniform float shadow_opacity = 0.44;
// xy = left foot local UV offset (-0.5..0.5), zw = right foot local UV offset (-0.5..0.5)
uniform vec4 foot_offsets = vec4(-0.14, -0.04, 0.14, 0.04);

void fragment() {
	vec2 p = UV - vec2(0.5);
	// Soft wide ambient drop shadow under torso/skirt
	vec2 p_body = vec2(p.x * 2.05, p.y * 2.30);
	float body_r2 = dot(p_body, p_body);
	float body_ao = exp(-body_r2 * 4.2) * 0.52;

	// Crisp twin heel-contact shadows anchored cleanly under both feet
	vec2 d_left = (p - foot_offsets.xy) * vec2(5.4, 4.6);
	vec2 d_right = (p - foot_offsets.zw) * vec2(5.4, 4.6);
	float foot_ao = exp(-dot(d_left, d_left) * 2.4) * 0.44
		+ exp(-dot(d_right, d_right) * 2.4) * 0.44;

	// Smooth outer edge fade guarantees zero visible quad boundary on bright concrete
	float edge_fade = 1.0 - smoothstep(0.30, 0.50, length(p));
	float alpha = clamp((body_ao + foot_ao) * edge_fade, 0.0, 0.78) * shadow_opacity;
	if (alpha < 0.004) {
		discard;
	}
	ALBEDO = shadow_color.rgb;
	ALPHA = alpha;
}
