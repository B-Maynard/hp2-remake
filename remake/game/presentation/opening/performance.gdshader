shader_type spatial;
render_mode cull_disabled;
uniform sampler2D portrait : source_color, filter_linear_mipmap_anisotropic;
uniform float jaw;
uniform float blink;
uniform vec4 features; // eye height, spacing, lip height, front plane
varying vec3 rest;

void vertex() {
	rest = VERTEX;
	float front = smoothstep(features.w-.042, features.w, VERTEX.z);
	float chin = (1.-smoothstep(features.z-.01, features.z+.014, VERTEX.y))*front;
	VERTEX.y -= jaw*.008*chin;
	VERTEX.z -= jaw*.004*chin;
}

void fragment() {
	vec3 base = texture(portrait, UV).rgb;
	vec2 p = vec2(abs(rest.x)-features.y, rest.y-features.x);
	float front = smoothstep(features.w-.033,features.w,rest.z);
	float eye = (1.-smoothstep(.8,1.1,length(p/vec2(.028,.017))))*blink*front;
	vec3 lid = mix(vec3(.22,.082,.045),vec3(.73,.39,.24),smoothstep(-.004,.006,abs(p.y+.003)));
	base = mix(base, lid, eye);
	float lip = length(vec2(rest.x/.029,(rest.y-features.z)/(.001+jaw*.006)));
	ALBEDO = mix(base,vec3(.067,.014,.012),smoothstep(.08,.4,jaw)*front*(1.-smoothstep(.75,1.12,lip)));
	ROUGHNESS = .67;
}
