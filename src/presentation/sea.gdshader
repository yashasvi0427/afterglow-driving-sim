shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_position = vec3(-.856,.132,-.5);
varying vec3 wp;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}
vec2 ripple(vec2 p){
	float time=TIME*.0013;
	vec2 flow = texture(grain,p*.00031+time*.27).rg - .5;
	vec2 small = texture(grain,p*.00599-time*.97+flow*.002).rg;
	vec2 big = texture(grain,p*.00178+flow*.001+time*.57).gb;
	vec2 swell = texture(grain,p*.00065-vec2(time*.34,0.)).br;
	return (small*1.09 + big*1.3 + swell*.72 - 1.555) * .115;
}
void fragment(){
	vec3 gaze = normalize(CAMERA_POSITION_WORLD - wp);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	vec2 q=vec2(wp.x*.58+wp.z*.18,wp.z*1.28-wp.x*.42);
	vec2 pos=ripple(q);
	vec3 n=normalize(vec3(pos.x,.978,pos.y));
	vec3 ray=reflect(-gaze,n);
	vec3 sun=normalize(sun_position);
	float sunlit=pow(max(0.,dot(normalize(ray.xz),normalize(sun.xz))),10.);
	float facing=max(0.,dot(n,gaze));
	float fresnel=pow(1.-facing,6.);
	vec3 deep=vec3(.097,.238,.293);
	vec3 middle=mix(vec3(.282,.402,.498),vec3(.78,.53,.368),sunlit);
	vec3 colour=mix(deep,middle,clamp(fresnel*.9+.17,0.,1.));
	colour+=vec3(.132,.103,.123)*(1.-smoothstep(.05,.25,abs(ray.y-.104)));
	float spot=max(0.,dot(ray,sun));
	colour+=vec3(.853,.527,.21)*(pow(spot,155.)*.52 + pow(spot,1850.)*2.14);
	colour+=vec3(.28,.156,.063)*sunlit*pow(max(0.,1.-abs(gaze.y)),8.);
	vec3 fog = mix(vec3(.785,.613,.571),vec3(1.,.735,.462),sunlit);
	ALBEDO = mix(colour,fog,1.-exp(-.00076*dist));
}
