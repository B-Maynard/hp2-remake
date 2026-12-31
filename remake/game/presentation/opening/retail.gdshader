shader_type spatial;
render_mode cull_disabled;
#include "res://presentation/storm/finish.gdshaderinc"
uniform bool enamel = false;
varying vec3 set_position;
varying vec3 set_axis;
uniform sampler2D paint : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D motion : filter_nearest,repeat_disable;
uniform ivec2 motion_layout = ivec2(0);
uniform vec3 frame;
uniform vec3 previous;
uniform float transition=1.0;
uniform int inspect_mode=0;
varying vec3 bary;
varying float occlusion;
varying flat int surface_kind;
uniform int compare_side=0;
uniform float jaw = 0.0;
uniform bool seated=false;
uniform float glow=0.;
uniform bool masked=false;
uniform bool animated=false;
uniform float relief=0.;
varying vec3 view_pos;
vec3 motion_point(int index, int row) {
	int width=textureSize(motion,0).x;
	int offset=row*motion_layout.x+index;
	return texelFetch(motion,ivec2(offset%width,offset/width),0).xyz;
}
vec3 sample_pose(int index, int shift) {
	return mix(motion_point(index,int(frame.x)+shift),
	           motion_point(index,int(frame.y)+shift),frame.z);
}
void vertex() {
	// The edited surface packs the material category and crevice shading
	// together. Zero retains the original PC shading.
	surface_kind=int(floor(UV2.y*.5));
	occlusion=UV2.y>0.0 ? UV2.y-2.0*float(surface_kind) : 1.0;
	int corner=VERTEX_ID%3;
	bary=vec3(float(corner==0),float(corner==1),float(corner==2));
	if (animated) {
		int id=int(UV2.x+.5);
		int rows=motion_layout.y;
		VERTEX=sample_pose(id,0)+jaw*sample_pose(id,2*rows);
		NORMAL=normalize(sample_pose(id,rows));
		if(transition<1.){
			vec3 last=mix(motion_point(id,int(previous.x)),
				motion_point(id,int(previous.y)),previous.z);
			VERTEX=mix(last,VERTEX,transition);
		}
		if(seated){
			VERTEX.y=max(.88,VERTEX.y);
			VERTEX.z+=.31*(1.-smoothstep(.9,1.32,VERTEX.y))*smoothstep(.17,.28,abs(VERTEX.x));
		}
	}
	set_position=VERTEX;
	set_axis=NORMAL;
	view_pos=(MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	if ((compare_side<0 && SCREEN_UV.x>=.5) || (compare_side>0 && SCREEN_UV.x<.5)) discard;
	vec4 tex=texture(paint,UV,-.38);
	if(masked && tex.a<.58) discard;
	vec3 base=tex.rgb;
	if(masked) {
		// Keep palette key colors from bleeding into ivy at lower mip levels.
		base.g=min(base.g,1.55*base.r+.04);
		base.rb=min(base.rb,vec2(base.g*1.7+.045));
	}
	vec3 detail=tex.rgb-texture(paint,UV,1.25).rgb;
	base=max(vec3(.0),base+.32*detail);
	vec3 n=normalize(NORMAL);
	float shine=.19;
	float roughness=.78;
	if (inspect_mode==0 && surface_kind>0) {
		// Only the low-resolution PC maps need procedural threads and hair.
		vec2 st=UV*vec2(256.);
		float near_view=textureSize(paint,0).x>256 ? 0. : 1.-smoothstep(.22,1.15,length(fwidth(st)));
		if (surface_kind==1 || surface_kind==6) {
			float row=sin(st.y*5.6);
			float weave=sin(st.x*6.28+row)*row;
			base*=1.+near_view*(weave*.112+.046*sin((st.x+st.y)*7.));
			base+=max(vec3(0.),detail)*.28;
			base+=vec3(.009,.014,.021)*pow(1.-abs(dot(n,VIEW)),3.);
			shine=.14;
			roughness=.85;
		} else if(surface_kind==2 || surface_kind==5) {
			base*=vec3(.98,.94,.95);
			shine=.145;
			roughness=.65;
		} else if(surface_kind==3) {
			base=vec3(.029,.021,.022);
			shine=.51;
			roughness=.43;
		} else if(surface_kind==4) {
			base*=1.+near_view*.08*sin(st.x*6.+sin(st.y*.54));
			shine=.175;
			roughness=.745;
		} else if(surface_kind==7) {
			shine=.25;
			roughness=.61;
		}
	}
	if(contrast>0. && inspect_mode==0){
		// Attach grain to the UVs of moving branches and vehicle panels.
		vec2 st = animated ? UV*3.0 : projection(set_position,set_axis)*courses;
		float height=finish_surface(st,base);
		n=weather_normal(view_pos,n,height,relief);
		roughness=enamel ? .52 : .87;
		shine=enamel ? .27 : .15;
	} else if(relief>0.){
		n=weather_normal(view_pos,n,dot(base,vec3(.25,.6,.15)),relief);
	}
	NORMAL=n;
	base=mix(base,vec3(dot(base,vec3(.28,.57,.15))),.12);
	if(inspect_mode>0){
		base=vec3(.64,.60,.52);
		if(inspect_mode==2){
			vec3 d=smoothstep(vec3(0.),fwidth(bary)*1.05,bary);
			base=mix(vec3(.025,.041,.06),base,min(d.x,min(d.y,d.z)));
		}
	}
	ALBEDO=base*occlusion;
	EMISSION=base*glow*occlusion;
	SPECULAR=shine;
	ROUGHNESS=roughness;
}
