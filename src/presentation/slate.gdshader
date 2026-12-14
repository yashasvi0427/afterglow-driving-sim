shader_type spatial;
render_mode cull_disabled,specular_disabled;
uniform sampler2D grain: repeat_enable,filter_linear_mipmap;
void fragment(){
	vec2 flat=UV*vec2(1.21,2.14);
	vec2 aa=fwidth(flat)*.688+.001;
	vec3 noise=texture(grain,UV*.011).rgb;
	float row=floor(flat.y);
	flat.x+=textureLod(grain,vec2(.41,row*.27),0.).g*3.;
	flat+=(noise.gb-.5)*.147;
	vec2 line=abs(fract(flat+.5)-.5);
	vec2 edges=(1.-smoothstep(vec2(.053)-aa,vec2(.053)+aa,line))*(1.-smoothstep(.1,.74,aa));
	vec3 shade=textureLod(grain,(floor(flat)+.47)*.00333,0.).rgb;
	vec3 grey=vec3(.378,.34,.325)*(.67+shade.r*.54+.186*noise.g);
	ALBEDO=mix(grey,vec3(.174,.161,.181),max(edges.x,edges.y)*.65);
	ROUGHNESS=1.;
}
