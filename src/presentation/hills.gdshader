shader_type spatial;
render_mode cull_disabled,specular_disabled;
uniform sampler2D grain: repeat_enable,filter_linear_mipmap;
varying vec3 wp;
varying vec3 wn;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 p=wp.xz+vec2(.37,.526)*wp.y;
	vec3 noise_value=texture(grain,p*.00054).rgb;
	vec3 tiny=texture(grain,p*.067).rgb;
	float fine=texture(grain,p*.0082).r-.5;
	float cover=texture(grain,p*.000146).g;
	float rough=texture(grain,p*.000031).b;
	float field=smoothstep(.25,.79,rough*.34+cover*.41+COLOR.r*.36);
	vec3 pine=mix(vec3(.078,.147,.159),vec3(.196,.313,.217),noise_value.g);
	vec3 grass=mix(vec3(.331,.371,.172),vec3(.573,.542,.276),COLOR.r*.71+noise_value.b*.29);
	float eye=length(CAMERA_POSITION_WORLD-wp);
	float woodland=mix(.46,.913,smoothstep(105.,645.,eye));
	vec3 forest=mix(grass,pine,field*woodland);
	float strata=sin(wp.y*3.544+wp.z*.218+wp.x*.316+noise_value.x*2.)*.039;
	float stone=smoothstep(.12,.63,COLOR.g+noise_value.x*.26+fine*.094);
	vec3 rock=mix(vec3(.229,.244,.261),vec3(.526,.482,.424),noise_value.g)+strata;
	vec3 ground=mix(forest,rock,stone*.97);
	ground=mix(ground,vec3(.417,.341,.264),COLOR.b*.49);
	ALBEDO=ground*(.724+.35*noise_value.r+.18*tiny.g+.161*fine);
	ROUGHNESS=.94;
}
