// Linear data maps. R is pigment, G height, B patchy ageing.
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float courses = 1.0;
uniform float contrast = 0.0;
uniform float weather = 0.0;

vec2 projection(vec3 p, vec3 axis) {
	vec3 a = abs(axis);
	if (a.y > max(a.x, a.z)) return p.xz;
	return vec2(a.x > a.z ? p.z : p.x, p.y);
}

float finish_surface(vec2 st, inout vec3 base) {
	vec3 grain = texture(surface_map, st).rgb;
	float patina = texture(surface_map, st.yx * .273 + vec2(.35,.72)).b;
	float mottling = (patina - .5) * .76;
	base *= max(.28, 1. + contrast * (OUTPUT_IS_SRGB ? .66 : 1.) * ((grain.r - .465) * 1.76 + mottling));
	float moss = smoothstep(.54,.79, patina * .68 + grain.b * .32);
	base = mix(base, base * vec3(.78,1.04,.65), weather*moss);
	return grain.g;
}

// Screen derivatives give relief on meshes without authored tangent frames.
vec3 weather_normal(vec3 p, vec3 n, float h, float depth) {
	vec3 dx=dFdx(p), dy=dFdy(p);
	vec3 r1=cross(dy,n), r2=cross(n,dx);
	float det=dot(dx,r1);
	vec3 slope=dFdx(h)*r1+dFdy(h)*r2;
	return normalize(n-depth*slope*sign(det)/max(.0000001,abs(det)));
}
