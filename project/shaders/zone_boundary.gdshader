shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D scene : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D mist : repeat_enable, filter_linear_mipmap;
uniform float radius;
uniform vec4 player_clock;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// Tile on both the cylindrical seam and the clock wrap, even after long rounds.
float fireflies(vec2 uv, float phase, float pixel) {
	vec2 grid = uv * vec2(96.0, 0.43);
	grid.y -= phase * 74.0;
	vec2 cell = mod(floor(grid), vec2(96.0, 74.0));
	vec3 hash = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	hash += dot(hash, hash.yzx + 33.33);
	vec2 seed = fract((hash.xx + hash.yz) * hash.zy);
	vec2 p = (fract(grid) - 0.20 - seed * 0.60) * vec2(1.0, 0.52);
	float d = abs(p.x) + abs(p.y);
	float flicker = 0.5 + 0.5 * cos(TAU * (seed.y + phase * 34.0));
	return (1.0 - smoothstep(0.012, 0.026 + 0.014 * seed.x + pixel * 0.35, d)) *
			flicker * (1.0 - smoothstep(0.04, 0.18, pixel));
}

void fragment() {
	// Forward+ reversed-Z. Both ray distances and the signed zone distance
	// use the horizontal plane, so height changes never move the ground line.
	float raw = textureLod(scene, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec3 delta = mat3(INV_VIEW_MATRIX) * (view.xyz / max(view.w, 0.000001));
	vec3 eye = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
	vec3 surface = eye + delta;
	float gap = length(surface.xz) - radius;
	// Clamp the footprint at depth breaks. Otherwise the depth jump from a
	// character silhouette to the next building can paint a false contour.
	float footprint = 2.0 * length(delta) / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
	float aa = min(max(fwidth(gap), 0.015), min(1.75, 0.015 + 15.0 * footprint));
	vec3 face = cross(dFdx(delta), dFdy(delta));
	float distance_xz = max(length(delta.xz), 0.0001);
	vec2 ray = delta.xz / distance_xz;
	float closest = -dot(eye.xz, ray);
	float side = dot(eye.xz, vec2(ray.y, -ray.x));
	float half_span = sqrt(max(0.0, radius * radius - side * side));
	float entry = closest - half_span;
	float exit_at = closest + half_span;
	// Let the near wall disappear at the camera's shoulder, keeping the
	// opposite wall in sight as the third-person camera crosses the edge.
	float hit = entry > 0.35 ? entry : exit_at;
	vec3 at = eye + delta * (hit / distance_xz);
	float edge = abs(gap);
	vec3 player = player_clock.xyz - NODE_POSITION_WORLD;
	float phase = player_clock.w / 160.0;
	float show = smoothstep(0.0, 4.5, half_span) * smoothstep(0.35, 3.8, hit);
	if (entry <= 0.35) show *= 1.0 - smoothstep(-1.7, 0.35, entry);
	show *= smoothstep(0.0, 0.14, distance_xz - hit) * (1.0 - smoothstep(62.0, 98.0, at.y));
	float pixel = clamp(length(fwidth(at)), 0.001, 1.0);
	if (edge > 1.85 && show <= 0.0) discard;
	vec3 wall = vec3(0.005, 0.40, 0.34);
	float alpha = 0.0;
	if (show > 0.0) {
		vec2 uv = vec2(atan(at.z, at.x) / TAU + 0.5, at.y);
		vec2 drift = vec2(uv.x * 12.0 + phase * 3.0, uv.y * 0.084 - phase * 9.0);
		float lod = max(0.0, log2(pixel * 10.0));
		float veil = textureLod(mist, drift, lod).r;
		vec2 wisps = vec2(uv.x * 33.0 + veil * 0.24 - phase * 5.0, drift.y * 2.0 - phase * 6.0);
		float curl = textureLod(mist, wisps, lod + 1.0).r;
		float stripe = smoothstep(0.50, 0.89, curl * 0.6 + veil * 0.4);
		float mote = fireflies(uv, phase, pixel);
		wall = mix(wall, vec3(0.025, 1.3, 0.77), stripe);
		wall += mote * vec3(1.20, 1.85, 1.45);
		alpha = show * (0.045 + 0.095 * veil + 0.13 * stripe + 0.68 * mote);
	}

	// A narrow luminous seam and a broken second line on the dangerous side.
	if (edge <= 1.85) {
		float horizontal = smoothstep(0.27, 0.85, abs(face.y) / max(length(face), 0.00000001));
		float width = 0.085 + aa * 0.85;
		float main = 1.0 - smoothstep(0.0, width, edge);
		float trim = 1.0 - smoothstep(0.0, width * 0.64, abs(gap - 0.43));
		float angle = atan(surface.z, surface.x);
		trim *= horizontal * smoothstep(-0.25, 0.26, cos(angle * 92.0)) * (1.0 - smoothstep(0.15, 0.56, aa));
		float halo = exp(-edge * 3.0);
		float glow = main * 0.93 + trim * 0.70 + halo * 0.34;
		vec3 core = mix(vec3(0.03, 1.8, 1.1), vec3(0.39, 2.85, 1.8), main);
		float warning = smoothstep(radius - 4.0, radius + 0.8, length(player.xz));
		core = mix(core, vec3(2.0, 0.69, 0.03), trim * (0.68 + warning * 0.32));
		vec3 local = surface - player;
		float protect = smoothstep(0.0, 0.18, local.y);
		local.y -= clamp(local.y, 0.30, 1.50);
		float ground = clamp(glow, 0.0, 1.0) * mix(0.29, 1.0, horizontal);
		ground *= mix(1.0, smoothstep(0.52, 1.08, length(local)), protect);
		wall = mix(wall, core, smoothstep(0.0, 0.64, ground));
		alpha = max(alpha, ground);
	}
	ALBEDO = wall;
	ALPHA = alpha;
}
