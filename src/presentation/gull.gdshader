shader_type spatial;
render_mode unshaded, cull_disabled;

void vertex() {
	float p=INSTANCE_CUSTOM.r*6.283185;
	float wing=abs(VERTEX.x);
	float flap=sin(TIME*11.8+p*3.)*smoothstep(-.3,.67,sin(TIME*1.66+p*2.4));
	VERTEX.y+=wing*wing*(flap*.67-.067);
	float t=TIME*(.184+.044*INSTANCE_CUSTOM.g)+p*.24;
	vec2 centre=vec2(17.*cos(t),37.*sin(t));
	vec2 heading=normalize(vec2(-17.*sin(t),37.*cos(t)));
	mat2 axes=mat2(vec2(-heading.y,heading.x),-heading);
	VERTEX.xz=axes*VERTEX.xz+centre;
	VERTEX.y+=1.8*cos(2.*t)+.28*cos(TIME*3.+p);
}
void fragment() {
	ALBEDO=COLOR.rgb;
}
