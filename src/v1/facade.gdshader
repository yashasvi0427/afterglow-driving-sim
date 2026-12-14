shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float dusk : hint_range(0.,1.) = 1.;
varying vec3 wp;
varying flat float category;
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	category=round(UV.x);
}
float hash21(vec2 v){
	vec3 p=fract(vec3(v.xyx)*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float span(float p,float a,float b,float aa){
	return smoothstep(a-aa,a+aa,p)*(1.-smoothstep(b-aa,b+aa,p));
}
float box_aa(vec2 p,vec2 w,float aa){
	vec2 d=abs(p)-w;
	return 1.-smoothstep(-aa,aa,max(d.x,d.y));
}
void fragment() {
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(n,VIEW)<0.)n=-n;
	NORMAL=n;
	vec3 face=normalize(mat3(INV_VIEW_MATRIX)*n);
	// Project by the dominant world axis. A derivative-dependent dot
	// product on metre coordinates causes windows to swim as you drive.
	float u=abs(face.z)>.671?wp.x:wp.z;
	float v=wp.y;
	float distance_m=length(VERTEX);
	vec2 g=vec2(u,v);
	float seed=hash21(vec2(floor(UV.y*31.+.2),category));
	vec3 fading=texture(grain,g*.00234).rgb;
	float mottling=texture(grain,g*.0221).r-.5;
	float patina=texture(grain,vec2(u*.015,v*.0032)).b-.5;
	vec3 finish=mix(vec3(.746,.609,.496),vec3(.935,.835,.686),seed);
	if(seed<.21)finish=vec3(.695,.755,.716);
	if(seed>.76)finish=mix(vec3(.93,.827,.67),vec3(.798,.639,.586),seed*.91);
	float code=mod(category,20.);
	bool old=code==1.;
	bool artdeco=code==2.;
	bool office=code==3.;
	if(old)finish=mix(vec3(.574,.434,.325),vec3(.911,.772,.568),seed);
	if(office)finish=mix(vec3(.543,.575,.607),vec3(.817,.788,.727),seed);
	if(artdeco)finish=mix(vec3(.848,.693,.637),vec3(.912,.793,.678),fading.r);
	float age=(mottling*.058+patina*.12+(fading.g-.5)*.15);
	vec3 plaster=finish+vec3(age);
	vec3 colour=plaster;
	float shiny=0.;
	float lamp=0.;
	if(category==64. || abs(face.y)>.82){
		colour=vec3(.524,.494,.469)+texture(grain,wp.xz*.0037).rrr*.147;
	} else if(category==65.){
		colour=plaster*1.14;
	} else {
		float h=office?3.29:3.24;
		float w=office?2.49:(old?3.15:3.674);
		bool ground=v<4.06;
		vec2 pitch=vec2(w,h);
		vec2 t=vec2(u+seed*5.,v-.86)/pitch;
		if(ground)t.y=(v-.05)/4.;
		vec2 uv=fract(t);
		vec2 id=floor(t);
		float aa=clamp(max(fwidth(t).x,fwidth(t).y)*.54,.003,.19);
		float r=hash21(id+seed);
		float d=abs(uv.x-.5);
		vec2 shape=vec2(.282,.291);
		if(ground)shape=vec2(.428,.403);
		if(office)shape=vec2(.44,.344);
		if(old && !ground)shape=vec2(.242,.297);
		vec2 q=uv-vec2(.5,ground?.431:.507);
		float pane=box_aa(q,shape,aa);
		float rim=box_aa(q,shape+vec2(.044,.04),aa);
		if(old){
			vec2 a=vec2(q.x,max(q.y-.08,0.)*.987);
			pane*=1.-smoothstep(shape.x-aa,shape.x+aa,length(a));
			rim*=1.-smoothstep(shape.x+.044-aa,shape.x+.044+aa,length(a));
			vec2 rows=fract(vec2(u/1.25+floor(v/.512)*.5,v/.512));
			colour-=vec3(.094)*max(1.-smoothstep(0.,.029,rows.x),1.-smoothstep(0.,.055,rows.y))*(1.-smoothstep(36.,126.,distance_m));
		}
		float ledge=span(uv.y,.047,.082,aa);
		float course=span(uv.y,.888,.955,aa);
		float reveal=span(uv.y,.83,.903,aa)*span(d,0.,shape.x+.13,aa);
		float beam=artdeco?span(d,.414,.482,aa):0.;
		vec3 trim=old?vec3(.813,.718,.583):(artdeco?vec3(.859,.553,.346):finish*1.091);
		colour*=1.-.193*span(uv.y,.74,.896,aa)-.12*reveal;
		colour=mix(colour,trim,max(max(course,ledge),beam));
		colour=mix(colour,plaster*(old?1.19:.82),rim);
		float floorlight=smoothstep(.865,.997,r)*dusk;
		vec3 glass=mix(vec3(.086,.135,.176),vec3(.288,.395,.458),r*.87+uv.y*.186);
		glass+=vec3(.133,.091,.082)*fading.r;
		if(office)glass=mix(vec3(.166,.267,.333),vec3(.519,.545,.562),fading.g)+uv.y*.049;
		if(ground){
			glass*=.628+.133*sin(id.x*18.31);
			glass+=vec3(.108,.057,.047)*span(uv.y,.07,.35,aa)*fract(.069*id.x+seed*3.);
		}
		glass*=.862+.138*span(q.x,-shape.x+.046,shape.x,.011);
		glass+=vec3(.059,.041,.018)*span(uv.y,.384,.536,aa)*(.32+r);
		if(r>.53 && r<.72 && !office){
			glass=mix(glass,finish*.592,smoothstep(.37,.39,uv.y));
			glass*=.91+.1*fract(uv.x*18.);
		}
		glass=mix(glass,vec3(.98,.649,.314),floorlight);
		float divider=max(span(abs(q.x),.0,.0175,aa),span(q.y,.129,.159,aa));
		if(ground)divider=max(divider,span(abs(q.x),.255,.276,aa));
		glass=mix(glass,office?finish*.91:vec3(.181,.164,.148),divider);
		glass*=1.-.23*smoothstep(.09,.265,q.y);
		float lintel=span(uv.y,.137,.184,aa)*span(q.x,-.366,.366,aa)*(old?1.:.55);
		colour=mix(colour,glass,pane);
		colour=mix(colour,trim,lintel);
		float balcony=(artdeco || (seed>.472 && !office && !old)) && !ground?1.:0.;
		vec2 rail=vec2(fract(uv.x*17.),uv.y);
		float fence=max(span(rail.y,.297,.322,aa),span(rail.y,.107,.303,aa)*span(rail.x,.37,.574,min(.31,aa*16.)));
		colour=mix(colour,vec3(.243,.239,.229),fence*balcony*(1.-smoothstep(31.,112.,distance_m)));
		colour*=.732+.268*smoothstep(.0,4.66,v);
		colour=mix(colour,plaster*.88,.324*smoothstep(167.,451.,distance_m));
		colour*=.835+.165*smoothstep(-.03,1.14,v);
		lamp=floorlight*pane*(1.-divider);
		shiny=pane;
	}
	ALBEDO=clamp(colour,vec3(.025),vec3(.989));
	ROUGHNESS=mix(.846,.304,shiny);
	SPECULAR=.19+shiny*.29;
	EMISSION=vec3(.63,.341,.139)*lamp;
}
