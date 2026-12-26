shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Keep the field pattern continuous across separate armour blocks.
// Vertex alpha is a mask for painted steel. Rubber, optics and canvas stay neutral.
uniform int pattern = 0;
varying vec3 local;
float grain(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
void vertex() {
	local = VERTEX;
}
void fragment() {
	vec2 p = local.xz + local.y * vec2(.37,.71);
	vec3 paint = COLOR.rgb;
	float dust = grain(floor(p*143.0)) - .5;
	float patch = grain(floor(p*6.0));
	if(pattern == 5) {
		float stripe = sin(p.x*4.8 + p.y*3.4 + sin(p.y*4.0) + patch*.73);
		paint *= stripe > .51 ? vec3(1.59,1.39,1.28) : (stripe < -.47 ? vec3(.56,.65,.67) : vec3(1.));
	} else if(pattern == 17) {
		float pixel = grain(floor(p*1.9))*.66 + patch*.34;
		paint *= pixel < .31 ? vec3(.46,.51,.51) : (pixel > .63 ? vec3(1.65,1.66,1.39) : vec3(.94,1.06,1.));
	} else if(pattern == 11) {
		float bands = sin(p.x*3.1-p.y*2.7 + sin(p.y*4.) + .42*patch);
		paint *= bands < -.5 ? vec3(.74,.67,.59) : vec3(1.05,1.04,1.);
	}
	vec3 base = mix(COLOR.rgb, paint, COLOR.a);
	float wear = pattern == 0 ? .12 : .20;
	base = mix(base,vec3(.55,.45,.33),wear*(1.-smoothstep(.15,1.71,local.y)));
	base *= .84 + dust*wear + .036*(patch-.5);
	// Contact shading in the turret ring, engine deck and suspension recesses.
	float inset = length((local.xz + vec2(.25,0.)) * vec2(.76,1.));
	base *= 1. - .36*(1.-smoothstep(1.27,1.96,inset))*(1.-smoothstep(1.51,1.8,local.y));
	base *= .68 + .32*smoothstep(.22,1.4,local.y);
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base,vec3(2.2));
	METALLIC = .12;
	ROUGHNESS = .65 + dust*.17;
}
