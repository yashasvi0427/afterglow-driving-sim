shader_type spatial;
render_mode cull_disabled;
varying vec2 point;
void vertex(){
	point = VERTEX.xz;
}
void fragment(){
	float r=length(point);
	float a=atan(point.y,point.x);
	float ring=smoothstep(.0,.009,abs(r-3.82));
	vec2 seam=abs(fract((point+.05)/2.24)-.5);
	float grid=smoothstep(0.,.003,min(seam.x,seam.y));
	float brushed=(.5+.5*sin(1090.*r+a*3.))*.011;
	float band=smoothstep(3.91,3.92,r);
	float etch=smoothstep(.044,.046,abs(fract(a*59./6.283+.5)-.5));
	float dial=(1.-etch)*smoothstep(3.58,3.59,r)*(1.-smoothstep(3.68,3.69,r));
	vec3 surface=mix(vec3(.156,.182,.2)+brushed,vec3(.056,.072,.092)*(.6+.4*grid),band);
	float gold=1.-ring+dial*.8;
	ALBEDO=mix(surface,vec3(.9,.59,.27),gold);
	ROUGHNESS=mix(.31,.58,band);
	METALLIC=.34;
	SPECULAR=.44;
	EMISSION=vec3(.44,.125,.025)*gold;
}
