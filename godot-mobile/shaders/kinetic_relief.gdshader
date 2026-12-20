shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform int region=0;
varying vec3 dye;
varying float age;
varying float visibility;
varying float glitter;
void vertex(){
	age=INSTANCE_CUSTOM.x;
	float seed=INSTANCE_CUSTOM.y;
	visibility=INSTANCE_CUSTOM.z;
	float clock=INSTANCE_CUSTOM.w*6.283185;
	vec3 skin=COLOR.rgb;
	dye=mix(skin,sqrt(max(skin,vec3(0.))),.25);
	vec3 p=VERTEX;
	glitter=0.;
	if(region==0){
		p.y+=.043*sin(clock+p.z*5.)*abs(p.z);
		glitter=.663*smoothstep(.61,.98,sin(1.83*clock+p.z*8.));
	} else if(region==1){
		float open=smoothstep(.06,.46,age)*(1.-smoothstep(.657,.98,age));
		float petal=smoothstep(.086,.116,p.y);
		float curl=petal*(1.-open);
		p.y+=length(p.xz)*curl*.697;
		p.xz*=1.-.69*curl;
		glitter=petal*open*.35;
		if(seed>.436 && petal>.5)dye=dye*vec3(1.,.713,.884);
	} else if(region==2){
		dye=mix(dye,vec3(.39,.176,.121),smoothstep(.31,.98,age));
		glitter=1.-smoothstep(.12,.77,age);
	} else if(region==3){
		float flap=1.13*sin(clock*8.+seed*39.)+.314;
		p.y+=abs(p.x)*sin(flap);
		p.x*=cos(flap);
		glitter=.273+.33*abs(sin(flap));
	} else if(region==4){
		// Swimming wave travels backwards down the spine. The short nose arc
		// leads both sets of fins, with increasing excursion towards the tail.
		float z=.347-p.z;
		float swim=clock*2.76-z*7.21+seed*3.4;
		p.x+=sin(swim)*(.018+z*z*.203);
		p.z+=z*z*.064*(1.+cos(swim*2.));
		p.y+=sin(clock*2.5-z*5.1)*z*.03;
		if(seed>.4)dye=mix(dye.bgr,vec3(.224,.815,1.),.27);
		glitter=.436*smoothstep(.45,.98,sin(clock*1.48-p.z*7.3))+.086;
	} else {
		float line=sin(2.*clock+dot(p.xz,vec2(6.,5.)));
		glitter=.79*smoothstep(.75,.965,line);
	}
	VERTEX=p;
}
void fragment(){
	float ndv=abs(dot(NORMAL,VIEW));
	float rim=pow(1.-clamp(ndv,0.,1.),2.3);
	vec3 key=mix(vec3(.654,.79,.882),vec3(1.,.947,.84),.58+.42*NORMAL.y);
	key*=.784+.253*ndv;
	vec3 lit=dye*(key+glitter*.41)+dye*rim*.193;
	if(region==2)lit+=glitter*vec3(.39,.081,.009);
	if(region==4)lit+=vec3(.022,.029,.033);
	ALBEDO=lit;
	ALPHA=visibility;
}
