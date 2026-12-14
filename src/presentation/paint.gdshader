shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 pigment : source_color = vec3(0.028,0.415,0.50);
uniform float coat : hint_range(0.0,1.0) = 0.65;
uniform bool window = false;
uniform vec3 sunset_dir = vec3(-0.861,0.117,-0.507);
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW,0.)).xyz);
	vec3 ray = reflect(-v,n);
	float fresnel = 0.04 + 0.96 * pow(max(0.,1.-dot(n,v)),3.);
	float height = ray.y;
	float rim = smoothstep(-.09,.02,height);
	float zenith = smoothstep(.015,.7,height);
	vec3 tint = mix(vec3(.95,.50,.255),vec3(.23,.36,.54),zenith);
	float city = (sin(ray.x*26.+ray.z*3.4+world_position.z*.14)+sin(ray.z*63.+world_position.x*.47)*.35);
	float mask = smoothstep(.064,.075, height + city * .07);
	vec3 light = mix(vec3(.09,.075,.105),tint,rim * (.12+.88*mask));
	vec3 sun = normalize(sunset_dir);
	light += vec3(1.,.76,.34) * (pow(max(0.,dot(ray,sun)),60.)*.28 + pow(max(0.,dot(ray,sun)),580.)*.9);
	ALBEDO = pigment * (window ? .37 : 1.0) * mix(.70,1.,smoothstep(-.4,.2,n.y));
	ROUGHNESS = window ? .14 : .26;
	METALLIC = window ? .15 : .32;
	SPECULAR = .55;
	EMISSION = light * (vec3(.36) + pigment*.48) * coat * (window ? (.39+.62*fresnel) : (.17+.8*fresnel));
	EMISSION += pigment * (window ? .08 : .14) * max(0.,n.y+.22);
}
