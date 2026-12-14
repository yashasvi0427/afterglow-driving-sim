shader_type spatial;
render_mode cull_disabled,specular_disabled;
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
varying float flicker;
varying vec3 world_normal;
void vertex(){
	vec3 position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	flicker=sin(position.x*.76+position.y+.64*position.z+TIME*1.73);
	VERTEX+=vec3(.036,.009,.023)*flicker*UV.y;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec3 leaf=texture(leaves,UV).rgb;
	if(leaf.r<.34){discard;}
	float lit=clamp(dot(world_normal,vec3(-.866,.315,-.51)),0.,1.);
	ALBEDO=COLOR.rgb*(.575+leaf.g*.608+leaf.b*.16+.017*flicker);
	ROUGHNESS=1.;
	EMISSION=ALBEDO*vec3(.26,.205,.09)*(.53+lit*.64);
}
