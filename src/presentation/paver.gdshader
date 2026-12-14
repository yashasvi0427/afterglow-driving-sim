shader_type spatial;
render_mode specular_disabled, cull_disabled;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
	vec2 p = UV / vec2(.385,.644);
	vec2 aa = max(vec2(.001),fwidth(p)*.61);
	p.y += .5*mod(floor(p.x),2.);
	vec2 line = abs(fract(p+.5)-.5);
	vec2 seam = (1.-smoothstep(vec2(.013)-aa,vec2(.013)+aa,line))*(1.-smoothstep(vec2(.12),vec2(.59),aa));
	float tile = textureLod(grain,(floor(p)+.5)*.00338,0.).r;
	float dirt = texture(grain,wp.xz*.0035).g;
	float grit = texture(grain,wp.xz*.148).b;
	ALBEDO = COLOR.rgb * (.766 + tile*.107 + dirt*.097 + grit*.075 - max(seam.x,seam.y)*.246);
	ROUGHNESS=1.;
}
