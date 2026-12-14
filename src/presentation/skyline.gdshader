shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Distant apartment blocks. Repeated bays fade to their mean colour over distance.
varying vec3 wp;
varying vec3 normal_global;
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_global=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	float d=length(wp-CAMERA_POSITION_WORLD);
	vec3 n=normal_global;
	float face=smoothstep(.46,.54,abs(n.x));
	float x=mix(wp.x,wp.z,face);
	vec2 m=vec2(x/3.46,(wp.y+.82)/3.32);
	vec2 a=fwidth(m)*.55+.008;
	vec2 b=abs(fract(m)-.5);
	vec2 r=1.-smoothstep(vec2(.316,.294)-a,vec2(.316,.294)+a,b);
	float side=1.-abs(n.y);
	float windows=mix(r.x*r.y,.365,smoothstep(.3,1.2,a.y))*side;
	float sun=clamp(dot(n,normalize(vec3(-.866,.385,-.504))),0.,1.);
	vec3 lit=COLOR.rgb*(vec3(.597,.554,.596)+vec3(.63,.371,.179)*sun);
	vec3 base=mix(lit,lit*vec3(.55,.614,.718),windows);
	float depth=mix(.684,1.,smoothstep(-6.,21.,wp.y));
	vec3 haze=vec3(.94,.696,.591);
	float falloff=1.-exp(-.00067*d);
	ALBEDO=mix(base*depth,haze,falloff*.972);
}
