shader_type spatial;
render_mode cull_disabled;
uniform sampler2D feather : source_color, filter_linear_mipmap;
uniform float phase;
void vertex() {
	float span = abs(VERTEX.x);
	float angle = sin(phase-1.1*span)*.72*smoothstep(.08,.26,span);
	float arm = max(0.,span-.09);
	VERTEX.x -= sign(VERTEX.x)*arm*(1.-cos(angle));
	VERTEX.y += arm*sin(angle);
}
void fragment() {
	ALBEDO = texture(feather,UV).rgb;
	ROUGHNESS = .83;
}
