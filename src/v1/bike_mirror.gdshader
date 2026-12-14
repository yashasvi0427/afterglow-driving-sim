shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back, fog_disabled;
uniform sampler2D feed : source_color, filter_linear;
uniform float side=1.0;
uniform bool circle=false;
void fragment() {
	vec2 p=2.0*UV-1.0;
	float r=length(p);
	if (r>1.0) discard;
	float x=0.5-side*0.155-p.x*(circle ? 0.17:0.245);
	vec3 c=texture(feed,vec2(x,UV.y)).rgb;
	ALBEDO=mix(c*vec3(.86,.92,.97)+vec3(.023,.036,.05),vec3(.18,.2,.23),smoothstep(.944,1.,r));
}
