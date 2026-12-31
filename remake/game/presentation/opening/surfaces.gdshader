shader_type spatial;
render_mode cull_disabled;
uniform vec4 pigment : source_color;
uniform int finish;
varying vec3 p;
varying vec3 n;
float hash(vec2 a) {
	vec3 t=fract(a.xyx*vec3(.1137,.0931,.1253));
	t+=dot(t,t.zyx+19.81);
	return fract(t.x*(t.y+t.z));
}
float band(vec2 a) {
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(a));
	vec2 i=floor(a);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
void vertex(){
	p=VERTEX;
	n=NORMAL;
}
void fragment(){
	vec2 st=abs(n.y)>.7?p.xz:(abs(n.z)>.7?p.xy:p.zy);
	float g=band(st*15.)*.38+band(st*59.)*.22+band(st*119.)*.21+band(st*239.)*.19;
	float shade=.84+.31*g;
	vec3 c=pigment.rgb;
	float gloss=.75;
	if(finish==1){
		float line=st.y*214.+6.*sin(4.*st.x+3.*st.y)+band(st*vec2(5.,42.))*3.;
		shade=.86+.19*g+.055*sin(line)+.12*band(st*vec2(2.,222.));
		gloss=.48;
	}else if(finish==2){
		vec2 q=st*vec2(3.9,10.9);
		q.x+=.5*mod(floor(q.y),2.);
		vec2 edge=abs(fract(q)-.5);
		float mortar=smoothstep(.448,.493,max(edge.x,edge.y));
		c=mix(c*(.58+hash(floor(q))*.64),vec3(.27,.23,.21),.69*mortar);
		shade=.5+.92*g;
	}else if(finish==3){
		vec2 cell=fract(st*vec2(7.,4.))-.5;
		float motif=abs(abs(cell.x)+abs(cell.y)-.36);
		shade=.71+.28*g+.21*step(.47,fract(st.x*7.))+.41*(1.-smoothstep(.0,.024,motif));
	}else if(finish==4){
		shade=.73+.34*g+.14*sin(st.x*121.);
		gloss=.58;
	}else if(finish==5){
		vec2 tile=st*vec2(1.6,2.);
		shade=.58+.45*g+.22*hash(floor(tile))-.22*step(.989,max(fract(tile.x),fract(tile.y)));
	}else if(finish==6){
		vec2 uv=vec2(atan(p.x,p.z),p.y);
		shade=.71+.43*band(uv*vec2(28.,13.))+.083*cos(uv.x*199.+p.y*33.);
		gloss=.54;
	}else if(finish==7){
		float grain=band(st*vec2(38.,4.)+g*.41);
		shade=.41+.77*grain+.54*g;
		gloss=.87;
	}else if(finish==8){
		float path=1.-smoothstep(1.,1.63,abs(p.x)+.35*sin(p.z*.76)+.23*g);
		vec2 slab=st*vec2(1.24,1.62);
		slab.x+=mod(floor(slab.y),2.)*.5;
		float gap=smoothstep(.447,.499,max(abs(fract(slab.x)-.5),abs(fract(slab.y)-.5)));
		c=mix(vec3(.045,.098,.061)*(.43+band(st*1.5)),vec3(.142,.137,.139)*(.6+hash(floor(slab))*.5),path*(1.-gap));
		shade=.26+1.3*g;
	}
	ALBEDO=c*shade;
	ROUGHNESS=gloss;
}
