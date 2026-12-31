shader_type sky;
uniform bool airborne = false;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
		mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}

void sky() {
	vec3 d = EYEDIR;
	float horizon = exp(-abs(d.y)*4.0);
	vec3 base = mix(vec3(.012,.021,.083),vec3(.085,.118,.23),horizon);
	vec2 p = d.xz / (.13 + abs(d.y)) * 1.6;
	float clouds = noise(p)*.5 + noise(p*2.3)*.3 + noise(p*5.1)*.15 + noise(p*11.)*.05;
	base += vec3(.102,.16,.25)*smoothstep(.42,.85,clouds);
	vec2 grid = SKY_COORDS*vec2(610.,305.);
	float star = step(.978,hash(floor(grid))) * (1.-smoothstep(.0,.28,length(fract(grid)-.5)));
	float moon = distance(d,normalize(vec3(-1.12,.44,-1.)));
	base += vec3(.76,.87,1.) * (star*smoothstep(.0,.2,d.y)+.3*exp(-moon*9.)+1.-smoothstep(.047,.048,moon));
	if (airborne && d.y < 0.) {
		vec2 uv = d.xz / (.04-d.y)*.89;
		uv.y += TIME*.45;
		vec2 warp=vec2(noise(uv*.86),noise(uv*1.4));
		uv+=warp;
		float f=.48*noise(uv)+.26*noise(uv*2.3)+.16*noise(uv*5.1)+.07*noise(uv*12.)+.03*noise(uv*24.);
		float silver=smoothstep(.29,.85,f);
		vec3 lower=mix(vec3(.031,.055,.116),vec3(.33,.44,.62),silver);
		base=mix(base,lower,smoothstep(.0,.18,-d.y));
	}
	COLOR = base;
}
