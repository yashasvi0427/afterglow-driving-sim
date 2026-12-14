shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain : hint_range(0.,1.) = 0.;
varying vec3 wp;
varying flat float layer;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	layer = floor(UV.x+.5);
}
float tile_joint(vec2 p) {
	vec2 v=abs(fract(p)-.5);
	vec2 px=clamp(fwidth(p),vec2(.001),vec2(.34));
	vec2 line=(1.-smoothstep(vec2(.012)-px*.51,vec2(.012)+px*.51,v))*(1.-smoothstep(.04,.34,px));
	return max(line.x,line.y);
}
void fragment(){
	// All surfaces in a cell share one submission. Derivatives give the
	// world-aligned horizontal and vertical faces correct flat shading.
	int s=int(layer);
	vec3 n=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(n,VIEW)<0.)n=-n;
	NORMAL=n;
	vec2 p=wp.xz;
	vec3 patch=texture(grain,p*.00118).rgb;
	float speck=texture(grain,p*.181).r-.5;
	float dust=texture(grain,p*.00511).g-.5;
	float stone=texture(grain,p*.0246).r-.5;
	float variation=speck*.066+stone*.05+dust*.062+(patch.b-.5)*.054;
	float road=.275+variation;
	vec3 colour=vec3(.91,.925,1.)*road;
	float rough=.782+.1*speck;
	float water=rain;
	if(s==1){
		colour=vec3(.445,.416,.403)+variation+.102*(patch.g-.5);
	} else if(s==2){
		colour=mix(vec3(.166,.264,.173),vec3(.417,.412,.225),patch.r)+variation;
	} else if(s==3){
		colour=vec3(.794,.686,.531)+variation;
	} else if(s==5){
		colour+=vec3(.122,.112,.089)-tile_joint(p*.202)*.061;
	} else if(s==7){
		colour=vec3(.437,.327,.226)+variation*1.72;
	} else if(s==8 || s==6){
		vec2 block=p*vec2(2.74,5.7);
		block.x+=.5*mod(floor(block.y+.5),2.);
		float gap=tile_joint(block);
		float alternate=fract((floor(block.x+.5)*.46+floor(block.y+.5)*.27)*.925);
		colour=mix(vec3(.485,.378,.34),vec3(.584,.526,.489),alternate*.473+patch.r*.552)+variation-gap*.11;
		if(s==6)colour*=vec3(.884,.912,.92);
	} else if(s==9){
		float line=step(.5,fract((p.x+p.y)*.48+sin(p.x*.34)));
		colour=mix(vec3(.211,.205,.219),vec3(.78,.738,.64),line)+variation;
	} else if(s==11 || s==14 || s==18 || s==20){
		colour=vec3(.614,.579,.524)+variation+stone*.106;
		if(s==14 || s==20)colour*=.684;
		if(s==18)colour=vec3(.91,.854,.723)+variation;
	} else if(s==12 || s==13){
		vec3 paint=s==12 ? vec3(.966,.91,.793):vec3(.977,.632,.195);
		colour=mix(colour,paint,clamp(.817+variation*2.6,0.,.98));
	} else if(s==15 || s==16 || s==17 || s==19){
		colour=vec3(.17,.154,.152)+variation*1.53;
		if(s==17)colour=vec3(.315,.307,.299)+variation;
		else if(s==16)water=max(water,.44);
		else if(s==19)colour+=vec3(.043);
	}
	if(s==4 || s==10){
		colour-=.026*tile_joint(vec2(p.x*.049,p.y*.158));
		if(wp.y< -2.){
			vec2 pool=mod(wp.xz+vec2(6.),12.)-vec2(6.);
			EMISSION=vec3(.061,.048,.035)*(1.-smoothstep(.6,6.,length(pool)));
		}
	}
	ALBEDO=colour*(1.-.177*water);
	ROUGHNESS=clamp(rough-water*(.258+patch.b*.16),.19,.99);
	SPECULAR=.26+.31*water;
}
