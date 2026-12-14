shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
void fragment(){
	vec2 delta=2.*UV-1.;
	float r=dot(delta,delta);
	float halo=(1.-smoothstep(.0,1.,r))*exp(-2.7*r);
	ALBEDO=vec3(1.,.492,.152);
	ALPHA=.164*halo+.32*exp(-24.*r);
}
