shader_type canvas_item;
render_mode unshaded;

// Positive map Y is world +Z. Both overlay contacts and this inverse
// transform use the same pair of horizontal unit vectors from the camera.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 bounds;
uniform vec4 axes;
uniform vec2 origin;
uniform vec3 safe_area;
uniform float reach;
uniform float radius_fraction;
uniform float cone_cos;

float line(float d, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(d));
}

void fragment() {
	vec2 q = (UV - 0.5) * (2.0 / radius_fraction);
	float radius = length(q);
	float aa = max(fwidth(radius), 0.001);
	vec2 world = origin + (axes.xy * q.x + axes.zw * q.y) * reach;
	vec2 uv = (world - bounds.xy) / bounds.zw;
	// Both atlases have a flat border. The clamped sampler continues it
	// beyond the projected area without a seam at the shore or range edge.
	vec3 base = texture(atlas, uv).rgb;
	// Fine 20 m grid is anchored in world space, distance rings in player space.
	float px = aa * reach;
	vec2 grid = abs(fract(world / 20.0 + 0.5) - 0.5) * 20.0;
	float gridline = line(min(grid.x,grid.y), 0.12 * px, 0.74 * px);
	float ring = line(abs(fract(radius * reach / 20.0 + 0.5) - 0.5) * 20.0, 0.25 * px, px * 0.72);
	base = mix(base, vec3(0.60,0.78,0.90), 0.095*gridline + 0.11*ring);
	float front = -q.y / max(radius, 0.0001);
	float cone = smoothstep(cone_cos - 0.015, cone_cos + 0.015, front);
	base = mix(base, vec3(0.17,0.80,0.99), cone * (1.0-smoothstep(0.09,0.97,radius)) * 0.21);
	base *= 1.0 - 0.25*smoothstep(0.75, 1.0, radius);

	if (safe_area.z > 0.0) {
		float over = length(world-safe_area.xy)-safe_area.z;
		float haze = smoothstep(0.0, px*3.0, over);
		base = mix(base, vec3(0.18,0.043,0.092), 0.36*haze);
		base = mix(base, vec3(0.004,0.047,0.063), 0.60*line(over,1.85*px,px));
		base = mix(base, vec3(0.09,0.95,0.66), line(over,0.83*px,0.71*px));
	}
	// Solid etched bezel and a short, soft shadow outside the map.
	float rim = smoothstep(1.0-aa*0.55, 1.0+aa*0.55, radius);
	vec3 ink = vec3(0.004,0.012,0.025);
	base = mix(base, ink, rim);
	base = mix(base, vec3(0.25,0.47,0.59), 0.7*line(radius-1.025,0.004,aa*0.65));
	float opacity = mix(0.94,0.99,rim) * (1.0 - smoothstep(1.035,1.095,radius));
	COLOR = vec4(base, opacity);
}
