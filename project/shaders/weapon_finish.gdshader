shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Mesh-builder alpha is a finish code, never opacity. UV-less parts use
// object-space grain so recoil and the inspection turntable cannot slide it.
uniform vec3 light_color : source_color = vec3(0.22, 0.68, 0.60);
uniform vec3 enamel = vec3(1.0);
uniform bool use_atlas = false;
uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic;
uniform vec3 primary : source_color = vec3(0.0);
uniform vec3 secondary : source_color = vec3(0.0);
uniform bool tint_primary = false;
uniform bool tint_secondary = false;

varying vec3 local_p;
void vertex() {
	local_p = VERTEX;
}

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031,0.1030,0.0973));
	p += dot(p, p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

// Trilinear value noise, faded before the grain falls below a pixel.
float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 t = smoothstep(vec3(0.0),vec3(1.0),fract(p));
	vec3 x = vec3(1,0,0), y = vec3(0,1,0), z = vec3(0,0,1);
	return mix(
		mix(mix(hash31(i),hash31(i+x),t.x),mix(hash31(i+y),hash31(i+x+y),t.x),t.y),
		mix(mix(hash31(i+z),hash31(i+x+z),t.x),mix(hash31(i+y+z),hash31(i+x+y+z),t.x),t.y),
		t.z) - 0.5;
}

void fragment() {
	float f = COLOR.a;
	float glow = 1.0 - step(0.12,f);
	float paint = step(0.12,f) - step(0.32,f);
	float rubber = step(0.32,f) - step(0.48,f);
	float steel = step(0.75,f) - step(0.93,f);
	float glass = step(0.93,f);
	float finish_metal = 1.0 - rubber - paint - glass - glow;
	vec3 pos = local_p * mix(vec3(840.0),vec3(1250.0,1250.0,96.0),steel);
	float aa = 1.0 - smoothstep(0.55,1.75,length(fwidth(pos)));
	float texture_grain = grain(pos)*aa;
	vec3 base = COLOR.rgb * mix(vec3(1.0),enamel,paint);
	float wood = rubber * smoothstep(0.02,0.06,base.r-base.g);
	vec3 rings = local_p * vec3(130.0,420.0,12.0);
	float veins = grain(rings) * (1.0-smoothstep(0.5,1.65,length(fwidth(rings))));
	base *= 1.0 + texture_grain*(0.14+0.33*rubber) + wood*veins*0.52;
	ALBEDO = base * (1.03+0.23*finish_metal) + vec3(0.003,0.004,0.006);
	METALLIC = 0.06*paint + 0.48*finish_metal + 0.30*steel;
	ROUGHNESS = 0.49 + 0.19*rubber + 0.065*paint - 0.075*steel - 0.35*glass + 0.11*texture_grain;
	SPECULAR = 0.38 + 0.10*steel - 0.14*rubber;
	CLEARCOAT = 0.13*paint + 0.65*glass + 0.14*wood;
	CLEARCOAT_ROUGHNESS = 0.30 - 0.16*glass;
	EMISSION = light_color*glow*1.9 + glass*vec3(0.012,0.032,0.044);
	// Multi-coated eyepiece. The highlight travels with the reflected view
	// direction across the curved glass, even in the isolated weapon viewport.
	if (f > 0.98 && f < 0.995 && !use_atlas) {
		vec3 ray = reflect(-VIEW, normalize(NORMAL));
		float sky = smoothstep(-0.12, 0.22, ray.y + 0.25*ray.x);
		float strip = smoothstep(0.0, 0.14, 0.14-abs(ray.y+0.34*ray.x-0.42));
		float edge = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0), 2.0);
		EMISSION = vec3(0.012,0.026,0.081)*sky + vec3(0.07,0.16,0.19)*strip
				+ vec3(0.18,0.05,0.27)*edge;
	}
	// The first surface of an articulated atlas gun keeps its baked maps.
	// Auxiliary meshes in the merged world model carry a negative U sentinel.
	if (use_atlas && UV.x > 0.0) {
		vec3 color = texture(base_map,UV).rgb;
		vec3 orm = texture(orm_map,UV).rgb;
		float tan_mask = smoothstep(0.018,0.065,color.r-color.b);
		float value = dot(color,vec3(0.22,0.71,0.07));
		vec3 frame = tint_primary ? primary*(0.55+value*6.0) : color;
		vec3 plate = tint_secondary ? secondary*(0.23+value*1.38) : color;
		ALBEDO = mix(frame,plate,tan_mask);
		NORMAL_MAP = texture(normal_map,UV).rgb;
		AO = orm.r;
		AO_LIGHT_AFFECT = 0.50;
		ROUGHNESS = clamp(orm.g,0.30,0.88);
		METALLIC = tint_secondary ? max(orm.b,0.35*tan_mask) : orm.b;
		SPECULAR = 0.44;
		CLEARCOAT = 0.0;
		EMISSION = vec3(0.0);
	}
}
