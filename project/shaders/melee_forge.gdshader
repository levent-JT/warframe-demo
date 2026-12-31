shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Object-space coordinates keep the grain fixed during swings and camera swaps.
// Vertex alpha encodes the surface, never optical transparency.
varying vec3 local_mm;
void vertex() {
	local_mm = VERTEX * 1000.0;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.0-2.0*t);
	return mix(mix(hash(i),hash(i+vec2(1,0)),t.x),
			   mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),t.x),t.y) - .5;
}

void fragment() {
	vec3 p = local_mm;
	vec2 uv = vec2(p.y + .57*p.x, p.z);
	float scale = length(fwidth(p));
	float fine = 1.-smoothstep(.18,1.15,scale);
	float mid = 1.-smoothstep(1.,4.5,scale);
	float wear = grain(uv*.11) * mid + grain(uv*.033)*.55;
	float pore = grain(uv*2.25) * fine;
	vec3 base = COLOR.rgb;
	float mat = COLOR.a;
	float rough = .57;
	float metal = 0.;
	vec3 normal = NORMAL;
	if (mat > .50) {
		// A directional grind on the steel, a more diffuse oxide on fittings.
		metal = .74;
		float brushed = grain(vec2(uv.x*3.8,uv.y*.08)) * fine;
		float lines = grain(vec2(uv.x*.92,uv.y*.028)) * mid;
		float finish = smoothstep(.57,.97,mat);
		rough = mix(.44,.23,finish) + .022*wear + .043*brushed;
		base *= 1.+wear*.05+brushed*.13+lines*.09;
		// Preserve the reflected sky/ground transition in the separate
		// first-person viewport, which has no arena reflection probes.
		vec3 r = reflect(-VIEW,NORMAL);
		float sky = smoothstep(-.12,.23,r.y+.3*r.x);
		float light_strip = 1.-smoothstep(.025,.32,abs(r.y+.28*r.x-.48));
		base *= mix(vec3(.76,.73,.68),vec3(1.21,1.3,1.43),sky) + light_strip*.48;
		if (mat < .7) {
			metal = .65;
			base *= 1.+wear*.42+pore*.3;
		}
		normal = normalize(NORMAL + vec3(.008*(lines+pore),.013*brushed,0.));
	} else if (mat > .34) {
		// Long growth lines follow the shaft, including the end grain at knots.
		float flow = .22*p.x + p.y + 3.5*grain(uv*vec2(.064,.011));
		float rings = sin(flow*2.15+sin(flow*.9)+p.z*.014);
		float fibres = grain(vec2(flow*1.7,p.z*.04));
		base *= 1.+.21*wear + (.11*rings+.32*fibres)*mid + .13*pore;
		rough = .46 + .085*wear + .09*fibres*mid;
	} else if (mat > .21) {
		// Plaited hide. The link repeats after 23 mm so moving pieces meet.
		float turn = atan(p.y,p.x+.0001);
		vec2 lattice = vec2(turn*4., p.z*(TAU/23.));
		vec2 across = vec2(lattice.x+lattice.y,lattice.x-lattice.y);
		vec2 strands = sin(across);
		// Alternating over/under leather strips. Only the upper strip
		// casts a seam across each crossing.
		float over = smoothstep(-.07,.07,strands.x*strands.y);
		float ridge = mix(abs(strands.x),abs(strands.y),over);
		float seam = smoothstep(.015,.23,ridge);
		base *= mix(1.,.33+.58*seam+.24*ridge+.16*over,mid) + .19*wear + .29*pore;
		rough = .51+.09*wear+.14*pore - .14*ridge*mid;
		vec2 slope = sign(strands)*cos(across);
		normal = normalize(NORMAL + vec3(1.,over*2.-1.,0.)*mix(slope.x,slope.y,over)*.123*mid);
	} else {
		// Oiled leather, ray skin or linen braid.
		float linen = step(mat,.09);
		float thread = sin(uv.x*8.+uv.y*4.)*sin(uv.y*8.-uv.x*4.);
		base *= 1.+.38*wear+.46*pore+.33*linen*thread*fine;
		rough = .56+.19*linen+.11*wear+.18*pore;
	}
	ALBEDO = base;
	NORMAL = normal;
	METALLIC = metal;
	ROUGHNESS = clamp(rough,.15,.88);
}
