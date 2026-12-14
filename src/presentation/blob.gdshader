shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float density = .73;
void fragment(){
	vec2 p = abs(2.*UV - 1.);
	float d = pow(pow(p.x,3.65)+pow(p.y,3.65),1./3.65);
	ALBEDO = vec3(.018,.015,.028);
	ALPHA = (1.-smoothstep(.40,1.0,d))*density;
}
