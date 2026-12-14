shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec2 plane;
void vertex(){
	plane=VERTEX.xz;
	NORMAL=vec3(0.,1.,0.);
}
void fragment(){
	vec3 texture_a=texture(grain,plane*.00092).rgb;
	vec3 texture_b=texture(grain,plane*.0031).rgb;
	vec3 lo=vec3(.196,.279,.193);
	vec3 hi=vec3(.518,.466,.391);
	ALBEDO=mix(lo,hi,texture_a.g+.21*(texture_b.b-.5));
	ROUGHNESS=1.;
}
