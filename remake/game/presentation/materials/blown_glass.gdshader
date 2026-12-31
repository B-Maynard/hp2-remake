shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Reflections from tall lancets and the warm overhead fittings, in hall space.
// Leave the body of the glass clear so the small stones are visible through it.
void fragment() {
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float rim = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0);
	float strip = abs(abs(reflected.x) - 0.82);
	float window = (1.0 - smoothstep(0.014, 0.055, strip))
		* smoothstep(-0.3, 0.3, reflected.y) * smoothstep(-0.1, 0.3, reflected.z);
	float glint = pow(max(0.0, dot(reflected, normalize(vec3(-0.38, 0.65, 0.58)))), 90.0);
	ALBEDO = vec3(0.26, 0.52, 0.68);
	ROUGHNESS = 0.11;
	EMISSION = vec3(0.31, 0.57, 0.76) * (0.19 + rim + window)
		+ vec3(1.0, 0.79, 0.53) * glint;
	ALPHA = min(0.88, 0.09 + 0.74 * rim + 0.52 * window + 0.78 * glint);
}
