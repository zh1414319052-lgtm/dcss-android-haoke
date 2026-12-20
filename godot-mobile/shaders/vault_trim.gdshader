shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D stone : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D weather : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D survey : filter_linear, repeat_disable;
uniform bool leaves=false;
uniform bool boughs=false;
uniform bool cloth=false;
uniform bool runner=false;
uniform bool lightwork=false;
uniform bool floor_metal=false;
// xy is the actual foot contact in the world. No contact means no extra light.
uniform vec4 contact_pulse=vec4(-300.,-300.,2.,0.);
uniform bool coping=false;
uniform bool window=false;
uniform bool door=false;
uniform bool lantern=false;
uniform bool jade=false;
uniform bool arch=false;
// 0 ordinary masonry, 1 closed leaf, 2 open passage.
uniform int lintel=0;
uniform int ornament=0;
varying vec3 wp;
varying vec3 tint;
varying vec3 wn;
varying vec3 lp;
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	tint=COLOR.rgb;
	lp=VERTEX;
	if (ornament==8 && VERTEX.y>.28) {
		VERTEX.x+=sin(TIME*5.1+wp.x*2.)*max(0.,VERTEX.y-.28)*.119;
		VERTEX.y+=cos(TIME*6.3+wp.z)*max(0.,VERTEX.y-.28)*.094;
	}
	if (cloth) {
		VERTEX.z+=.023*sin(2.0*TIME+VERTEX.x*6.0+wp.x)*clamp(1.65-VERTEX.y,0.,1.);
	}
	if (leaves) {
		VERTEX.x+=.021*sin(TIME*1.53+wp.z*4.)*sin(TIME*.64+wp.x)*min(1.,VERTEX.y*3.);
	}
	if (coping) {
		TANGENT=normalize(transpose(mat3(MODEL_MATRIX))*vec3(1.,0.,0.));
		BINORMAL=normalize(transpose(mat3(MODEL_MATRIX))*vec3(0.,0.,1.));
	}
}
void fragment() {
	if (!FRONT_FACING) { NORMAL=-NORMAL; }
	vec2 uv=vec2(wp.x+.64*wp.y,wp.z+.81*wp.y)*.711;
	vec3 grain=texture(stone,uv).rgb;
	float age=clamp(dot(grain,vec3(.39,1.16,.39)),.1,1.0);
	float patina=smoothstep(.03,.37,tint.r-tint.b);
	float metal=patina*step(.20,tint.g);
	vec2 tile_uv=(wp.xz/1.8+.5)/vec2(textureSize(survey,0));
	float vis=smoothstep(.03,.67,texture(survey,tile_uv).g);
	vec3 pigment=mix(tint,sqrt(tint),.36);
	vec3 base=pigment*mix(.46,1.19,age);
	if (leaves || cloth) { base=pigment*(.94+.22*age); }
	if (leaves) {
		// Luminous pigments on the light-facing leaf tips. Dark bark at the root.
		float leaf=clamp((max(pigment.g,pigment.r)-min(pigment.g,pigment.r)) * 2.3,0.,1.);
		float tip=boughs?smoothstep(.6,1.75,wp.y):smoothstep(.02,.32,wp.y);
		// The crown gets a bright rim from the brass sconces. Preserve the
		// cool folds of the inner leaves and soften the facing cuticle.
		base*=mix(.64,boughs?.866:1.055,tip);
		EMISSION=base*vec3(1.,.83,.67)*(.058+.201*leaf)*(.35+.65*tip)*vis;
		metal=0.;
	}
	if (coping) {
		vec2 top=wp.xz*.452;
		vec3 rocky=texture(stone,top).rgb;
		vec3 moss=texture(weather,wp.xz*.29).rgb;
		float veins=clamp(moss.g*1.28-moss.r*.28,.0,1.);
		float wear=smoothstep(.16,.54,veins+age*.29-.19);
		base=pigment*vec3(.63,.74,.84)*(.26+rocky*1.8)*(.63+age*.43);
		base=mix(base,vec3(.20,.265,.16)*moss*1.91,wear*.81);
		base*=vec3(.896,.823,.774);
		base+=vec3(.047,.032,.019);
		// Soften grazing reflections at the broken edge of the vault.
		float near_eye=1.-smoothstep(5.,8.5,length(wp-CAMERA_POSITION_WORLD));
		base*=1.-.205*near_eye;
		base+=vec3(.026,.034,.044)*(.68+.37*age)*(.116+.884*vis)*(1.-.69*near_eye);
		base*=vec3(.906,.855,.82);
		EMISSION=vec3(.026,.015,.007)*(1.-smoothstep(.144,.275,base.g));
		NORMAL_MAP=texture(relief,top).rgb;
		NORMAL_MAP_DEPTH=1.63;
	}
	if(door) {
		vec3 wood=texture(stone,vec2(lp.x*1.9,lp.y*.094+sin(lp.x*12.)*.07)).rgb;
		vec3 knots=texture(weather,vec2(lp.x*.37,lp.y*.28)).rgb;
		float board=step(.001,pigment.r-pigment.b)*step(pigment.g,.31)*step(.155,pigment.r);
		float stain=(.15+wood.r*2.+knots.r*.39);
		base=mix(base,pigment*stain*vec3(1.34,.84,.59),board);
	}
	if(floor_metal){
		if(abs(wn.y)>.53) {
			NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(0.,1.,0.));
		}
		float tarnish=clamp(texture(weather,wp.xz*.62).g*2.38,.24,1.);
		base*=vec3(1.03,.997,.91)*(.78+.22*tarnish);
		base+=vec3(.081,.075,.081)*(1.-smoothstep(.06,.29,max(base.r,base.b)));
		EMISSION=base*vec3(.288,.226,.17)*vis;
		EMISSION+=vec3(.021,.027,.032)*vis;
		// Blue plique-à-jour enamel in the outer disk catches a broad reflection.
		float enamel=step(.95, length(lp.xz))*(1.-smoothstep(.018,.14,pigment.r-pigment.b));
		float sheen=clamp(.59+.37*tarnish+.161*sin(wp.z*1.6+wp.x*.33+TIME*.412),.5,1.);
		base+=vec3(.11,.146,.164)*enamel*sheen;
		metal*=.37;
	}
	if (window) {
		float blue=step(pigment.r*1.3,pigment.b)*step(.01,pigment.b);
		float ray=smoothstep(.57,1.38,lp.y);
		vec3 glass=mix(vec3(.015,.048,.07),vec3(.068,.445,.57),ray);
		float streak=abs(sin(lp.x*27.3+lp.y*13.)*cos(lp.y*31.));
		EMISSION=blue*glass*(.58+.39*streak)*vis*(.75+.25*age);
	}
	if (arch) {
		float upper=smoothstep(.57,1.69,wp.y);
		EMISSION=base*vec3(.269,.211,.169)*(.17+2.04*upper*upper)*vis;
	}
	if (runner) {
		vec3 wool=texture(weather,wp.xz*.241).rgb;
		vec3 nap=texture(stone,wp.zx*vec2(1.7,3.1)).rgb;
		float fade=clamp(wool.g*2.77+nap.r*.64,.23,.94);
		float brass=step(.228,pigment.g);
		base=pigment*(.52+.53*fade)*mix(vec3(1.18,.325,.57),vec3(1.16,1.06,.82),brass);
		base*=mix(.66,1.,smoothstep(.0,.075,.748-abs(lp.z)));
		EMISSION=base*vec3(.41,.106,.084)*vis;
		metal=brass*.31;
	}
	if (jade) {
		float vein=smoothstep(.30,.73,pigment.g);
		vec3 rock=texture(weather,wp.xz*.48+wp.y*.13).rgb;
		float glint=1.-clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.);
		vec3 stratum=vec3(.043,.147,.205)*(.32+rock*2.28+age*.57);
		stratum+=vec3(.076,.238,.206)*smoothstep(.21,.40,age)*pigment.g;
		base=mix(stratum,pigment*vec3(.79,.92,.98)*(.83+.22*age),vein);
		float lit=.55+.45*max(0.,wn.y);
		EMISSION=(base*vec3(.098,.25,.29)+vec3(.067,.259,.247)*vein*glint*glint)*vis*lit;
		metal=.31+.62*vein;
	}
	if (lantern) {
		EMISSION=vec3(1.44,.81,.308)*(.95+.095*sin(TIME*3.4+wp.x+wp.y))*vis;
	}
	if (ornament==1) {
		// Each pane is a different piece of glass, behind the metalwork.
		float jewel=step(.23,max(pigment.b,pigment.r)) * step(.086,abs(pigment.r-pigment.b));
		float stained=(1.-step(.969,lp.z))*jewel;
		float glint=.71+.18*sin(TIME*.75+lp.x*4.8+lp.y*2.3)+.11*cos(lp.y*9.+TIME);
		vec3 lit=pow(pigment,vec3(.82))*vec3(1.6,1.55,2.1);
		EMISSION=lit*(stained*.94*glint+.14)*vis;
		base*=1.04;
		metal*=1.-stained;
	} else if (ornament==2) {
		// Library spines, woven silk, and gilt tooling.
		vec2 coord=vec2(lp.x*17.,lp.y*2.61);
		float paper=texture(stone,coord).r;
		base=pigment*(.88+paper*.74);
		EMISSION=base*vec3(.34,.23,.21)*vis;
	} else if (ornament==3) {
		// The winged sentinel catches skylight on its gilded edges.
		float inset=.21+.8*max(0.,dot(wn,normalize(vec3(.2,.95,.33))));
		base*=vec3(.82,1.07,1.05)*(.86+.47*inset);
		EMISSION=base*vec3(.215,.38,.415)*(.77+.45*inset)*vis;
		EMISSION+=vec3(1.,.591,.12)*patina*vis*.41;
		metal=.59;
	} else if (ornament==4) {
		float wick=step(.82,pigment.r)*step(pigment.b,.29)*step(.55,pigment.g);
		EMISSION=(vec3(1.,.472,.083)*wick*(1.39+.19*sin(TIME*3.7+lp.x*4.6))+base*vec3(.7,.53,.26))*vis;
	} else if (ornament==5){
		float cap=smoothstep(.055,.43,lp.y);
		float light=.687+.157*sin(TIME*1.91+wp.x*1.49+wp.z*2.7);
		EMISSION=pigment*vec3(.56,.78,1.1)*(.28+.82*cap)*vis*light;
		base=pigment*.85;
		metal=.19;
	} else if (ornament==6) {
		base=vec3(.336,.348,.369)*(.55+age*.69);
		EMISSION=vec3(.119,.112,.127)*vis*(.612+age);
		metal=0.;
	} else if (ornament==8) {
		float flame=smoothstep(.18,.32,lp.y)*step(length(lp.xz),.199);
		float pulse=.98+.112*sin(TIME*4.7+wp.z*3.)+.044*sin(TIME*9.7+wp.x);
		EMISSION=(base*vec3(.48,.266,.145)+vec3(1.396,.524,.11)*flame*pulse)*vis;
		metal=.81-.78*flame;
	} else if (ornament==7) {
		base=pigment*vec3(1.27,1.,.7);
		EMISSION=base*vec3(.54,.42,.36)*vis;
	}
	if (cloth) {
		EMISSION=base*vec3(.264,.144,.089)*vis;
	}
	float ground=(leaves || floor_metal || coping)?1.:.73+.27*smoothstep(.02,.47,wp.y);
	if (arch && wn.y>.68 && wp.y>1.29) {
		base=mix(base,vec3(.472,.504,.526),.28);
		metal*=.16;
	}
	// A paired door seen from above used to look like a single pale wall.
	// Bronze jambs surround an enamel lozenge. Unlatching splits the inlay.
	if(lintel>0 && lp.y>2.03) {
		vec2 q=abs(lp.xz);
		vec2 m=vec2(.918,.322)-q;
		float aa=clamp(.69*length(fwidth(lp.xz)),.006,.032);
		float band=min(m.x,m.y);
		float border=1.-smoothstep(.006,.006+aa,abs(band-.063));
		float stripe=1.-smoothstep(.003,.003+aa,abs(band-.096));
		float strip=1.-smoothstep(.012,.012+aa,min(abs(q.x-.665),abs(q.x-.715)));
		float keel=1.-smoothstep(.007,.007+aa,q.y);
		float edge=min(q.x*.646+q.y,1.);
		float join=lintel==1?0.:.228;
		float gem=abs(q.x-join)*.623+q.y;
		float shield=1.-smoothstep(.175,.175+aa,gem);
		float pin=1.-smoothstep(.072,.072+aa,gem);
		float flank=1.-smoothstep(.006,.006+aa,abs(gem-.151));
		float star=1.-smoothstep(.015,.015+aa,abs(q.x-.794)+q.y*.54);
		float edging=max(max(border,.54*stripe),max(strip*step(.053,band),star));
		edging=max(edging,max(flank,keel*(1.-shield)*step(.1,edge)*step(.03,band)));
		float tarnish=texture(weather,lp.xz*vec2(.64,.54)+wp.xz*.114).g;
		float dye=clamp(.43+age*.74+tarnish*.79,.56,1.37);
		base=mix(vec3(.057,.091,.124),vec3(.112,.064,.043),.47*age)*dye;
		base+=vec3(.08,.045,.019)*step(band,.04);
		base=mix(base,vec3(.626,.343,.131)*dye,edging);
		vec3 bead=lintel==1?vec3(1.,.455,.093):vec3(.192,.588,.677);
		base=mix(base,bead*.52,pin);
		metal=mix(.19,.76,edging);
		float glint=clamp(.37+.45*sin(lp.x*7.3+lp.z+age)+.36*tarnish,.04,.97);
		EMISSION=(mix(vec3(.075,.036,.014),vec3(.308,.17,.063),glint)*edging+
			bead*pin*(lintel==1?.41:.22)+vec3(.33,.246,.14)*pin*step(.0,lp.z+lp.x*.11))*vis;
	}
	ALBEDO=base*ground*mix(.36,1.0,vis);
	ROUGHNESS=floor_metal?.67:mix(.68,.31,metal);
	METALLIC=metal*.43;
	SPECULAR=(coping||(arch && wn.y>.68))?.064:(leaves?.08:(floor_metal?.18:.35));
	if (lightwork) {
		float pulse=.96+.13*sin(TIME*1.33+wp.x*2.4+wp.z);
		EMISSION=vec3(.23,.96,1.18)*pulse*vis*(floor_metal?1.:clamp(.17+tint.b,0.,1.));
	}
	if ((floor_metal || runner) && contact_pulse.z<1.24) {
		float t=contact_pulse.z;
		float distance_to_sole=length(wp.xz-contact_pulse.xy);
		float band=distance_to_sole-t*(floor_metal?4.55:2.41);
		float peak=1.-smoothstep(.058,.307,abs(band));
		float wake=1.-smoothstep(.02,.754,abs(band+.201));
		float level=vis*contact_pulse.w*smoothstep(.0,.063,t)*(1.-smoothstep(.212,1.185,t));
		if (floor_metal) {
			vec3 echo=mix(vec3(.116,.718,.98),vec3(1.15,.662,.153),patina);
			EMISSION+=level*echo*(peak*.93+wake*.357)*(.47+.53*age);
		} else {
			EMISSION+=level*vec3(.72,.31,.081)*peak*metal*2.32;
			// Velvet darkens under pressure, settling as the foot rises.
			ALBEDO*=1.-.23*level*(1.-smoothstep(.07,.388,distance_to_sole))*(1.-smoothstep(.09,.416,t));
		}
	}
}
