// All distances are in the unscaled, original face plane. The lash,
// brow and skin surfaces see the same weights in both drawing passes.
// x = signed smile, y = brow focus, z = brow lift, w = head scale.
uniform vec4 expression = vec4(0.);
vec3 shape_face(vec3 p,vec2 rest) {
	if (expression.w<.001) return p;
	float side = abs(rest.x);
	float y = rest.y;
	float brow = smoothstep(1.356,1.377,y)*(1.-smoothstep(1.388,1.415,y));
	brow *= smoothstep(.005,.022,side)*(1.-smoothstep(.052,.081,side));
	float outer = smoothstep(.02,.058,side);
	float mouth = 1.-smoothstep(.004,.017,abs(y-1.302));
	mouth *= 1.-smoothstep(.014,.031,side);
	float smile = expression.x*mouth;
	float corner = smoothstep(.002,.016,side);
	vec3 d = vec3(sign(rest.x)*.0016*corner*smile,
		smile*(.0032*corner-.00038) + brow*(expression.z*.004 + expression.y*(.004*outer-.0049)),.00056*smile);
	d *= expression.w;
	vec3 u = 2.*cross(outfit_lids.xyz,d);
	return p+d+outfit_lids.w*u+cross(outfit_lids.xyz,u);
}
