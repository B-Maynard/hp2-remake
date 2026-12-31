shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform sampler2D vapour : filter_linear_mipmap, repeat_enable;
varying vec3 local;
void vertex(){
	local = VERTEX;
}
void fragment(){
	vec2 uv = vec2(local.x + .47*local.z,local.y) * .21;
	float cloud = texture(vapour, uv + vec2(.017*TIME,0.)).b;
	float edge = max(0.,dot(NORMAL,VIEW));
	ALBEDO = vec3(.41,.52,.74)*(.75+.35*cloud);
	ALPHA = .43*smoothstep(.05,.87,edge)*smoothstep(.1,.62,cloud);
}
