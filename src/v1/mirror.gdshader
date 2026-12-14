shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, fog_disabled;
uniform sampler2D feed : source_color, filter_linear;
uniform bool round_shape=false;
void fragment(){
	vec2 p=UV-0.5;
	if(round_shape && length(p)>.5)discard;
	vec2 radius=vec2(.426,.35);
	if(!round_shape && length(max(abs(p*vec2(1.,.65))-radius,0.))>.07)discard;
	vec3 colour=texture(feed,vec2(1.-UV.x,UV.y)).rgb;
	ALBEDO=colour*vec3(.88,.93,.98)+vec3(.016,.032,.04)+.022*UV.x;
}
