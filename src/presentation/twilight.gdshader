shader_type sky;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_position = vec3(-.856,.132,-.5);
uniform float gold : hint_range(0.,1.)=1.;
float cloud(vec2 a){
	vec3 c=textureLod(grain,a,0.).rgb;
	vec2 shift=textureLod(grain,a*.43,0.).rg-.5;
	float f=.52*c.g;
	f+=.264*textureLod(grain,a*2.11+shift*.00078,0.).b;
	f+=.133*textureLod(grain,a*4.31+shift*.003,0.).r;
	f+=.063*textureLod(grain,a*9.0+shift*.002,0.).g;
	return f;
}
void sky(){
	vec3 p = normalize(EYEDIR);
	vec3 sun = normalize(sun_position);
	float d=length(p-sun);
	float h=max(.0,p.y);
	float warm=exp(-1.38*d);
	vec3 equator = mix(vec3(1.,.693,.53),vec3(1.,.764,.488),warm*1.25);
	vec3 top = vec3(.155,.322,.525);
	vec3 zenith = mix(vec3(.385,.532,.697),top,smoothstep(.28,1.0,h));
	vec3 haze = mix(equator,vec3(.847,.593,.599),smoothstep(.0,.26,h));
	vec3 sky = mix(haze,zenith,smoothstep(.028,.62,h));
	sky = mix(sky,vec3(1.,.709,.416),warm*.74*(1.-smoothstep(.13,.78,h)));
	// Stretched high cirrus plus broken, darker bands closer to the bay.
	vec3 daylight=mix(vec3(.806,.875,.915),vec3(.145,.448,.78),smoothstep(-.04,.62,h));
	sky=mix(daylight,sky,gold);
	if (p.y>0.) {
		vec2 uv=p.xz/(h+.068);
		float style=cloud(uv*vec2(.0038,.0134)+vec2(.061,.023));
		float broad=cloud(uv*vec2(.0018,.006)+vec2(.304,.473));
		float banks=smoothstep(.49,.681,style*.6+broad*.4)*(1.-smoothstep(.35,.6,h))*smoothstep(.008,.077,h);
		float cirrus=smoothstep(.49,.73,cloud(uv*vec2(.0153,.067)+vec2(.541,.651)))*smoothstep(.12,.51,h);
		vec3 rose=mix(vec3(.571,.426,.505),vec3(.967,.648,.506),warm*1.2);
		vec3 underside=mix(vec3(1.0,.826,.63),vec3(1.,.74,.48),warm);
		vec3 lit=mix(underside,rose,smoothstep(.04,.57,banks));
		lit=mix(mix(vec3(.99,.983,.961),vec3(.655,.724,.815),banks),lit,gold);
		sky=mix(sky,lit,banks*.69);
		sky=mix(sky,vec3(.975,.755,.671),cirrus*.35);
	}
	sky+=vec3(.43,.212,.072)*exp(-4.65*d) + vec3(.573,.342,.176)*exp(-20.5*d);
	float disc=1.-smoothstep(.031,.033,d);
	sky=mix(sky,vec3(1.47,1.21,.84),disc);
	float line=1.-smoothstep(.0,.044,abs(p.y+.004));
	sky=mix(sky,vec3(1.,.781,.61),.33*line);
	sky=mix(vec3(.235,.228,.318),sky,smoothstep(-.16,.002,p.y));
	COLOR=sky;
}
