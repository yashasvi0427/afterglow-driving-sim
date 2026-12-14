shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool mountain = false;
uniform float rain : hint_range(0.,1.) = 0.;
varying vec3 wp;
varying vec4 section;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	section = COLOR;
}

float speck(vec2 p){ return texture(grain,p).r-.5; }
float border(float x, float width, float pixel) {
	return 1.-smoothstep(width-pixel,width+pixel,abs(x));
}
void fragment(){
	vec2 m = wp.xz;
	float a = UV.x;
	float d = UV.y;
	float grains = speck(m*.195) + .57*speck(m*.061);
	float chips = texture(grain,m*.0061).g;
	float dust = texture(grain,m*.0014).b;
	float fine = texture(grain,m*.0185).r;
	float lanes = max(1.,floor(section.r*5.+.5));
	float lane_pos = a*lanes;
	float edge = min(a,1.-a);
	float tire = 1.-smoothstep(.033,.152,abs(abs(fract(lane_pos)-.5)-.207));
	float grime = (1.0-smoothstep(.002,.12,max(0.,edge)));
	float asphalt = .282 + .071*grains + .064*(chips-.5) + .066*(dust-.5) + .052*(fine-.5) - .032*tire - .044*grime;
	float joint = border(fract(d*.155+.012*chips)-.5,.0016,max(.001,fwidth(d)*.11));
	asphalt -= joint * .044;
	vec3 tar = vec3(.91,.925,1.)*asphalt;
	if (mountain){
		tar *= vec3(1.12,1.12,1.02);
		tar = mix(tar,vec3(.53,.43,.34)+.05*grains,grime*.52);
	}
	// Paint has a little chipped aggregate and constant real-world dash length.
	float aa = min(.12,max(.002,.67*fwidth(lane_pos)));
	float outside = border(edge*lanes-.082,.019,aa);
	float dash = smoothstep(.04,.08,fract(d/8.))*(1.-smoothstep(.405,.42,fract(d/8.)));
	float inner = border(fract(lane_pos+.5)-.5,.0175,aa) * step(.15,edge*lanes);
	float mark = max(outside,inner * (mountain ? .96 : dash));
	float opacity = clamp(.85+grains*.44+(chips-.5)*.4,0.,1.);
	vec3 colour = mix(vec3(.96,.913,.796),vec3(.962,.671,.252),mountain ? inner : 0.);
	// Section.g controls junction gaps in the paint, b is the concrete mix.
	tar += vec3(.095,.088,.063)*section.b;
	ALBEDO = mix(tar,colour,mark*opacity*section.g) * (1.-.18*rain);
	ROUGHNESS = clamp(.735+.11*grains-.045*tire-.26*rain,.31,.98);
	SPECULAR = .28+.23*rain;
}
