shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx,cull_disabled;
// Pigment & highlights are sculpted in the bind pose. World-space textures
// would slide over a bent elbow. UV2 is {finish, optional dye group}.
uniform sampler2D weave_map:filter_linear_mipmap,repeat_disable;
uniform vec3 tint = vec3(1.);
uniform vec3 enamel:source_color = vec3(.16,.63,.65);
uniform float draw : hint_range(0.,1.)=.0;
uniform float antiquity : hint_range(0.,1.)=.0;
varying vec3 pigment;
varying vec4 finish;
varying float shine;
varying float nap;
varying float pattern;
varying float texture_class;

void vertex(){
	if(UV2.y>2.5){
		if(UV2.y>3.5){
			if(abs(VERTEX.y)<.18)VERTEX.x+=draw*.406;
			else {
				VERTEX.x+=draw*.158;
				VERTEX.y-=sign(VERTEX.y)*.053*draw;
			}
		}else{
			float u=clamp((abs(VERTEX.y)-.132)/.488,0.,1.24);
			VERTEX.x+=.158*draw*u*u;
			VERTEX.y-=sign(VERTEX.y)*.053*draw*u*u;
		}
	}
	int k=int(round(UV2.x));
	float metal=0.;
	float roughness=.68;
	float glint=.0;
	float highlight=.26;
	float rim=0.;
	float warmth=.105;
	float weave=0.;
	if(k==1){roughness=.56;warmth=.155;rim=.08;}
	else if(k==2){roughness=.775;weave=1.;rim=.24;}
	else if(k==3){roughness=.55;weave=.42;rim=.07;}
	else if(k==4||k==5||k==13){metal=.68;highlight=.484;roughness=.305;rim=.075;warmth=.118;if(k==5){metal=.614;roughness=.294;warmth=.168;}if(k==13){roughness=.223;warmth=.209;}}
	else if(k==6){roughness=.485;rim=.25;warmth=.096;weave=-1.;}
	else if(k==12||k==14){roughness=k==12?.76:.565;rim=k==14?.324:.191;warmth=.116;weave=k==12?-2.:.723;}
	else if(k==7||k==15){roughness=.158;metal=.27;highlight=.54;glint=k==15?.71:.39;rim=.174;warmth=.21;}
	else if(k==8){metal=.22;roughness=.255;highlight=.45;rim=.092;}
	else if(k==9||k==10){metal=k==10?.54:.231;roughness=.417;weave=k==10?2.:1.5;rim=.082;}
	else if(k==11){roughness=.424;metal=.07;warmth=.157;}
	else if(k==16){roughness=.47;warmth=.162;rim=.087;}
	// Godot's spatial vertex COLOR already contains linear pigment.
	pigment=COLOR.rgb*(.79+.22*COLOR.rgb);
	if(UV2.y>.5&&UV2.y<1.5)pigment*=tint;
	if(UV2.y>1.5&&UV2.y<2.5)pigment=mix(pigment,enamel*dot(pigment,vec3(.48,.9,.51)),.87);
	finish=vec4(metal,roughness,highlight,warmth);
	shine=glint;
	nap=rim;
	pattern=weave;
	texture_class=(k==6||k==14)?4.:((k==4||k==5||k==10||k==13)?3.:(k==2?2.:(k==3?1.:0.)));
}
void fragment(){
	vec3 n=normalize(NORMAL);
	if(!FRONT_FACING)n=-n;
	NORMAL=n;
	float grazing=1.-clamp(dot(VIEW,n),0.,1.);
	float fresnel=grazing*grazing;
	vec3 base=pigment;
	vec2 tex=UV*vec2(102.,83.);
	// The thread and grain directions travel with each pattern piece.
	// Hold the footprint inside one swatch even if the UV is minified.
	if(texture_class>.5){
		float tex_id=texture_class-1.;
		vec2 region=vec2(mod(tex_id,2.),floor(tex_id*.5));
		bool strand=tex_id>2.5;
		vec2 local_uv=UV*(strand?vec2(.674,1.17):vec2(2.72,1.516));
		if(strand)local_uv.x+=.032*sin(12.83*UV.y+UV.x*7.14);
		vec2 map_uv=region*.5+.033+.434*(1.-abs(fract(local_uv*.5)*2.-1.));
		vec3 sample0=texture(weave_map,map_uv,-.38).rgb;
		float patina=dot(sample0,vec3(.36,.52,.12));
		float level=tex_id<.5?.189:(tex_id<1.5?.246:(strand?.23:.472));
		float footprint=length(fwidth(local_uv));
		float strength=1.-smoothstep(.052,.351,footprint);
		float value=clamp(patina/level,.49,1.62);
		float amount=strand?.846:(tex_id<.5?.667:.481);
		base*=mix(1.,value,amount*strength);
		if(strand)base=mix(base,base*vec3(1.28,1.143,1.068),max(0.,value-1.)*strength);
	}
	if(pattern<-1.5){
		// Short fur follows the limb's UVs and fades out at a distance.
		vec2 grain=UV*vec2(86.,18.);
		float wavy=grain.x+.35*sin(grain.y*1.3+grain.x*.31);
		float bristle=cos(wavy*5.67+1.27*sin(wavy*3.98+.63*grain.y));
		float wool=smoothstep(.18,.77,abs(sin(.99*wavy-.73*grain.y)));
		float fine=1.-smoothstep(.23,.89,length(fwidth(grain)));
		base*=vec3(1.034,.943,.895)*(1.+(.064*bristle+.052*wool-.022)*fine+.037*sin(wavy*.344+grain.y*.812));
	}else if(pattern<-.1){
		float line=UV.x*21.+.167*sin(UV.y*6.31+.7)*cos(UV.x*15.);
		float softness=1.-smoothstep(.12,.59,fwidth(line));
		float grooves=.5+.23*cos(line*6.283)+.16*cos(line*1.478)+.096*sin(line*2.6);
		base*=mix(.963, .882+grooves*.29, softness);
		float wave=1.-smoothstep(.076,.256,abs(UV.y-.384-.13*sin(6.283*UV.x)));
		base*=vec3(.911,.842,.891)+wave*vec3(.225,.198,.159);
	}else if(pattern>1.2){
		vec2 stitch=UV*vec2(30.,17.);
		stitch.x+=.5*floor(stitch.y);
		vec2 d=fract(stitch)-vec2(.5,.46);
		float links=abs(length(d*vec2(1.,.776))-.339);
		float aa=clamp(1.-4.7*length(fwidth(stitch)),.0,1.);
		float ridge=(1.-smoothstep(.013,.11,links))*aa;
		base*=1.+ridge*(.25-d.y);
	}else if(pattern>.04){
		float aa=1.-smoothstep(.13,.85,length(fwidth(tex)));
		base*=1.+.064*pattern*aa*sin(tex.x*6.283)*sin(tex.y*6.283);
	}
	// Cool grazing highlights keep dark hair and steel legible against rock.
	float spec=finish.x;
	float gleam=.56+.44*sin(8.6*n.x+4.5*n.y-2.8*n.z);
	vec3 reflected=vec3(.29,.51,.72)*(spec*.127+.032*nap)*gleam;
	float trim=antiquity*spec;
	base=mix(base,base*vec3(1.36,1.08,.64),trim*.69);
	ALBEDO=base;
	METALLIC=spec;
	ROUGHNESS=finish.y;
	SPECULAR=finish.z;
	EMISSION=base*(finish.w+shine)+reflected*(.47+.53*fresnel)+fresnel*(nap*sqrt(base)*.68+.056*vec3(.51,.74,.96));
	EMISSION+=trim*vec3(.58,.27,.093)*(.072+fresnel*.34);
}
