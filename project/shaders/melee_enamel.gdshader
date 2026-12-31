shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 light_color : source_color = vec3(0.12, 0.85, 1.0);
varying vec3 object_p;

void vertex() {
	object_p = VERTEX;
}

void fragment() {
	float glow = 1.0 - step(.11, COLOR.a);
	float metal = smoothstep(.47,.6,COLOR.a);
	float polished = smoothstep(.73,.8,COLOR.a);
	vec3 base = mix(COLOR.rgb,light_color*.10,glow);
	vec3 r = reflect(-VIEW,NORMAL);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW),0.,1.), 3.);
	// Wide reflection bands keep forged bevels legible even in the shaded arena.
	float horizon = r.y + r.x*.43;
	float strip = 1.0-smoothstep(.045,.21,abs(horizon-.34));
	float grain = sin(object_p.y*3700.+1.4*sin(object_p.z*23.)) * (1.-smoothstep(.0002,.0018,fwidth(object_p.y)));
	float flash = smoothstep(.5,.98,sin(object_p.z*4.+TIME*1.8));
	ALBEDO = base*(.90+.09*grain+.06*sin(9.*object_p.z));
	METALLIC = .45*metal+.33*polished;
	ROUGHNESS = .46-.14*metal-.066*polished+.025*grain;
	CLEARCOAT = .28;
	CLEARCOAT_ROUGHNESS = .28;
	EMISSION = base*(.11+.26*rim+.44*strip*metal) + light_color*glow*(.73+.37*flash);
}
