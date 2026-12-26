shader_type spatial;
// Crisp Genshin-style Cel Shader for HD Keqing (刻晴) — bright anime colors, clean 2-step shadow ramp, soft rim light!
render_mode unshaded, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_alpha_scissor = false;
uniform float alpha_cutoff = 0.42;
uniform vec3 light_dir = vec3(0.45, 0.72, 0.52);
uniform bool face = false;
uniform bool hair = false;
uniform float flash_amount = 0.0;
// Breath, signed stride, head yaw, head tilt. Positions are in imported model metres.
uniform vec4 pose = vec4(0.0);

mat2 turn(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

void vertex() {
	vec3 p = VERTEX;
	float side = sign(p.x);
	float arm = smoothstep(0.152, 0.315, abs(p.x)) * smoothstep(0.70, 0.87, p.y);
	float foot = 1.0 - smoothstep(0.15, 0.84, p.y);
	float head = smoothstep(1.225, 1.266, p.y);
	float step_x = pose.y * side;
	p.x += pose.y * foot * 0.128;
	p.y += max(0.0, step_x) * foot * 0.069;
	p.z += step_x * foot * 0.044;
	p.x -= side * arm * (0.10 + pose.x * 0.008);
	p.y -= arm * 0.052;
	p.z -= arm * step_x * 0.11;
	if (hair) {
		p.x -= (1.0 - head) * (pose.y * 0.042 + pose.x * 0.014);
	}
	mat2 yaw = turn(-pose.z * head);
	mat2 tilt = turn(pose.w * head);
	p -= vec3(0.0, 1.375, 0.018);
	p.xz = yaw * p.xz;
	p.xy = tilt * p.xy;
	p += vec3(0.0, 1.375, 0.018);
	NORMAL.xz = yaw * NORMAL.xz;
	NORMAL.xy = tilt * NORMAL.xy;
	p.y += pose.x * 0.008 * smoothstep(0.85, 1.21, p.y);
	VERTEX = p;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (use_alpha_scissor && tex.a < alpha_cutoff) {
		discard;
	}
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) {
		n = -n;
	}
	vec3 l = normalize((VIEW_MATRIX * vec4(light_dir, 0.0)).xyz);
	float ndl = dot(n, l);
	float ramp = face ? smoothstep(-0.55, 0.35, ndl) : smoothstep(-0.14, 0.11, ndl);
	vec3 shade = face ? vec3(0.88, 0.73, 0.78) : vec3(0.60, 0.57, 0.77);
	vec3 lit = tex.rgb * mix(shade, vec3(1.09, 1.06, 1.08), ramp);
	float edge = abs(dot(n, VIEW));
	float rim = (1.0 - smoothstep(0.14, 0.54, edge)) * smoothstep(-0.2, 0.65, ndl);
	float shine = max(dot(n, normalize(l + VIEW)), 0.0);
	float gloss = smoothstep(0.84, 0.99, shine) * (hair ? 0.19 : 0.066);
	lit += vec3(0.64, 0.69, 1.0) * (rim * 0.22 + gloss) * (face ? 0.12 : 1.0);
	// Ink on the grazing band, no additional draw pass or transparent sorting.
	lit = mix(lit * 0.28 + vec3(0.016, 0.008, 0.031), lit, smoothstep(0.015, face ? 0.064 : 0.13, edge));
	ALBEDO = mix(lit, vec3(1.45, 0.83, 0.34), flash_amount);
}
