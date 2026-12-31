shader_type spatial;
#include "finish.gdshaderinc"

uniform vec4 colour : source_color;
uniform float depth;
uniform float rough;
uniform float metal;
uniform bool anchored;
uniform bool water;
uniform float flare = 0.;
uniform vec3 clearing = vec3(0.);
uniform sampler2D soil : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 earth : source_color;
uniform vec4 ember : source_color = vec4(.87,.32,.08,1.);
varying vec3 p;
varying vec3 axis;
varying vec3 view_position;

void vertex() {
	p = anchored ? (MODEL_MATRIX * vec4(VERTEX,1.)).xyz : VERTEX;
	axis = anchored ? MODEL_NORMAL_MATRIX * NORMAL : NORMAL;
	view_position = (MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 st = projection(p,axis) * courses;
	vec3 base = colour.rgb;
	float h;
	if (water) {
		vec2 flow = vec2(.023,.057)*TIME;
		h = texture(surface_map,st+flow).b * .55 + texture(surface_map,st.yx-flow).b * .45;
		base *= .65+h*.85;
		EMISSION = base*.26;
	} else {
		h = finish_surface(st,base);
		// The mound and the surrounding lawn share one world-space edge.
		if (clearing.z > 0.) {
			vec3 ground = texture(soil,p.xz*.39).rgb;
			float radius = length(p.xz-clearing.xy)/clearing.z;
			float blend = 1.-smoothstep(.62,1.08,radius+.64*(ground.b-.5));
			base = mix(base,earth.rgb*(.46+ground.r),blend);
			h = mix(h,ground.g,blend);
		}
		EMISSION = ember.rgb * flare * (.4+h*.6);
	}
	ALBEDO = base;
	ROUGHNESS = clamp(rough+(h-.5)*.15,.26,1.);
	METALLIC = metal;
	SPECULAR = .27;
	NORMAL = weather_normal(view_position,normalize(NORMAL),h,depth);
}
