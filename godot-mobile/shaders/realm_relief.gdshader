// Brass, bark and fired stone share one shader. All motion remains local to
// the mesh. The engine never gets extra information from outside the survey.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D weather : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D survey : filter_linear, repeat_disable;
uniform int kind = 0;
uniform vec2 hero=vec2(-90.);
uniform float movement=1.;
uniform vec4 step_origin=vec4(-500.,-500.,2.,0.);
varying vec3 wp;
varying vec3 tint;
varying vec3 lp;
varying float pulse;
mat2 turn(float a) {return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
void vertex(){
	lp=VERTEX;
	tint=COLOR.rgb;
	vec3 wc=MODEL_MATRIX[3].xyz;
	float phase=wc.x*1.89+wc.z*2.34;
	float t=TIME*movement;
	pulse=.78+.22*sin(1.87*t+phase);
	if(kind==2 || kind==3 || kind==4){
		// Roots remain fixed while leaves, vines and seed heads bend.
		float frond=smoothstep(.02,.19,COLOR.g-COLOR.r);
		float weight=kind==2?smoothstep(.35,2.23,lp.y)*frond:
			(kind==3?clamp(1.7-lp.y,0.,1.):smoothstep(.02,.54,lp.y));
		float breath=sin(1.72*t+phase+.7*lp.y)*.67+sin(3.11*t+phase+lp.x*3.)*.33;
		VERTEX.xz+=vec2(.052,.027)*breath*weight;
		if(kind==4){
			vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
			vec2 away=p.xz-hero;
			float brush=(1.-smoothstep(.08,.72,length(away)))*weight;
			VERTEX.xz+=(transpose(mat3(MODEL_MATRIX))*vec3(away.x,0.,away.y)).xz*brush*.68;
			VERTEX.y-=brush*.124;
		}
	} else if(kind==8) {
		VERTEX.y+=.065*sin(t*2.38+phase);
		VERTEX.x+=.102*sin(t*.97+phase)+.064*cos(lp.y*8.+t*4.)*max(0.,.1-lp.y);
	} else if(kind==10){
		VERTEX.z+=.011*sin(t*6.9+lp.y*15.+lp.x*8.);
		VERTEX.y+=.011*cos(t*11.8+lp.x*14.)*step(.38,lp.y);
	} else if(kind==11 || kind==12){
		// A matched pair of 24 and 15 teeth.
		mat2 gear=turn(kind==11?t*.151:-t*.2416+.089);
		VERTEX.xy=gear*VERTEX.xy;
		NORMAL.xy=gear*NORMAL.xy;
	} else if(kind==15) {
		float a=fract(lp.y*2.169+lp.x*.211+t*1.51);
		VERTEX.y=.135+.941*a*(1.-a)+lp.z*.028;
		VERTEX.z+=a*.178;
	} else if(kind==14){
		float a=sin(TIME*22.73+phase*.05);
		VERTEX.y+=abs(VERTEX.x)*(.08+.90*a);
		VERTEX.x*=1.-.24*a*a;
	} else if(kind==18){
		// Hanging forged-iron war banner cloth ripple (anchored at top bar y~1.68).
		float drape=smoothstep(1.66,.32,lp.y);
		float sway=sin(t*2.15+phase+lp.y*3.2)*.038+sin(t*3.7+lp.x*4.1)*.014;
		VERTEX.z+=sway*drape;
		VERTEX.x+=cos(t*1.8+phase+lp.y*2.4)*.016*drape;
	} else if(kind==20){
		// Living slime bio-sacs breathe gently along surface normal.
		float sac=smoothstep(.08,.34,COLOR.g-COLOR.r*.65);
		float breath=sin(t*2.4+phase+lp.y*3.5)*.024*sac;
		VERTEX+=NORMAL*breath;
	} else if(kind==22 || kind==25){
		// Zot wall astrolabe rings counter-rotate in local XY around local origin (0,0,0).
		mat2 spin=turn(kind==22?t*.42:-t*.68+.4);
		VERTEX.xy=spin*VERTEX.xy;
		NORMAL.xy=spin*NORMAL.xy;
	} else if(kind==23){
		// Grand ZotNexus celestial gimbal rings precess smoothly around local (0,0,0).
		mat2 ry=turn(t*.36);
		mat2 rx=turn(sin(t*.48)*.22);
		VERTEX.xz=ry*VERTEX.xz;
		NORMAL.xz=ry*NORMAL.xz;
		VERTEX.yz=rx*VERTEX.yz;
		NORMAL.yz=rx*NORMAL.yz;
	} else if(kind==24){
		// Sculpted BossHalo slowly orbits around local Y.
		mat2 halo=turn(t*.85);
		VERTEX.xz=halo*VERTEX.xz;
		NORMAL.xz=halo*NORMAL.xz;
	}
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	if(!FRONT_FACING){ NORMAL=-NORMAL; }
	vec2 uv=(wp.xz+vec2(.77,1.17)*wp.y)*.461;
	vec3 grain=texture(weather,uv).rgb;
	vec3 dye=(kind>=17 && kind<=26)?mix(tint,sqrt(max(vec3(.0),tint)),.14):mix(tint,sqrt(max(vec3(.0),tint)),.32);
	float age=clamp(dot(grain,vec3(.68,1.41,.79)),.11,1.);
	vec3 base=dye*mix((kind>=17 && kind<=26)?.78:.51,(kind>=17 && kind<=26)?1.06:1.07,age);
	float seen=smoothstep(.308,.788,texture(survey,(wp.xz/1.8+.5)/vec2(textureSize(survey,0))).g);
	float blue=smoothstep(.106,.307,dye.b-dye.r);
	float gold=smoothstep(.065,.278,dye.r-dye.b)*smoothstep(.23,.616,dye.g);
	float time=TIME*movement;
	float gloss=.12+.5*gold;
	vec3 radiance=vec3(0.);
	if(kind==1){
		// Sun ring, feathers and porcelain face.
		float back=step(1.41,lp.y)*gold;
		float hymn=.84+.16*sin(2.5*time+lp.x*3.);
		radiance=dye*(.058+.588*back*hymn+blue*.76);
		base*=1.073;
	} else if(kind==2 || kind==3 || kind==4){
		float foliage=smoothstep(.013,.19,dye.g-dye.r);
		float tip=smoothstep(.08,.6,lp.y);
		float bloom=smoothstep(.58,.89,max(max(dye.r,dye.b),dye.g));
		if(kind==2){bloom*=smoothstep(.19,.55,dye.b);dye*=vec3(.94,.89,1.15);tip=smoothstep(.13,2.71,lp.y);}
		base=dye*mix(.704,1.09,age)*(.68+.42*tip);
		radiance=dye*(foliage*.098+(.446+.172*pulse)*bloom)*tip;
		gloss=.154;
	} else if(kind==5 || kind==6){
		float embers=smoothstep(.708,.95,dye.r)*smoothstep(.28,.61,dye.r-dye.b);
		float flame=sin(lp.y*5.-time*3.9+sin(lp.x*13.+wp.z+time*1.62))*sin(lp.x*21.-time*1.22);
		float edge=.52+.48*sin(lp.y*12.+time*4.8+lp.x*6.);
		float heat=smoothstep(-.79,.82,flame+.47*edge);
		vec3 lava=mix(vec3(.78,.064,.006),vec3(1.,.696,.141),heat);
		radiance=lava*embers*(kind==6?.72:1.18);
		radiance+=vec3(.237,.045,.008)*(.78+.26*edge)*(1.-smoothstep(.1,.74,abs(lp.x)))*(kind==6?.18:1.);
		base*=vec3(.746,.6,.49);
		gloss*=.63;
	} else if(kind==7 || kind==8){
		float flicker=.81+.12*sin(lp.y*5.2+time*4.)+.07*sin(6.23*time-wp.x);
		float shade=kind==8?.26:0.;
		radiance=dye*blue*(.689+shade)*flicker;
		if(kind==8){
			base*=.43;
			radiance+=dye*(.094+.349*pow(1.-abs(dot(NORMAL,VIEW)),2.));
		}
	} else if(kind==9 || kind==10){
		gloss=kind==10?1.:max(.26,gloss);
		if(kind==10){
			float x=lp.x*2.83;
			float y=lp.y*.64+time*1.674;
			vec3 flow=texture(weather,vec2(x,y)).rgb;
			float rivulet=sin(lp.x*91.+flow.g*.775+sin(lp.y*3.1+time*2.1)*.67);
			float spray=smoothstep(.37,.639,max(flow.r,flow.b)+rivulet*.078);
			float foam=1.-smoothstep(.18,.3,lp.y);
			float gleam=pow(abs(dot(NORMAL,VIEW)),3.);
			base=mix(vec3(.043,.197,.227),dye*.71,clamp(.226+.55*flow.g+.168*rivulet,.14,.83));
			radiance=vec3(.056,.219,.263)*(.29+flow.g)+vec3(.283,.538,.596)*(spray+.57*foam)+vec3(.16,.23,.28)*gleam*.42;
		} else {
			// Pale ceramic diffuses the traveller's warm close light.
			float ivory=smoothstep(.34,.63,min(dye.r,dye.g));
			base*=mix(vec3(.83),vec3(.38,.465,.482),ivory);
			gloss*=.53;
			radiance=dye*blue*.31*pulse;
		}
	} else if(kind>=11 && kind<=13){
		float wave=smoothstep(.86,1.,cos(wp.x*.82+wp.z*1.13-time*1.58+lp.y*3.));
		gloss=.333+.61*gold;
		radiance=dye*(gold*(.126+.235*wave)+blue*.37);
		base*=1.11;
	} else if(kind==16){
		float r=length(wp.xz-step_origin.xy);
		float wave=1.-smoothstep(.08,.34,abs(r-2.62*step_origin.z));
		float light=wave*(1.-smoothstep(.37,.92,step_origin.z))*step_origin.w;
		base=dye*mix(.41,.84,age);
		radiance=dye*(.043+light*.46);
		gloss=.12+.29*gold;
	} else if(kind==15){
		radiance=dye*.45;
	} else if(kind==14){
		radiance=dye*.24;
		gloss=.05;
		seen=1.;
	} else if(kind==17){
		// War-Forge iron, burnished brass & flickering furnace embers (strictly on hot orange-gold).
		float hot=smoothstep(.65,.94,dye.r)*smoothstep(.24,.56,dye.r-dye.b);
		float flick=.76+.24*sin(time*4.6+lp.x*9.+wp.z*2.1);
		gloss=.26+.54*gold;
		radiance=mix(vec3(.88,.22,.02),vec3(1.,.72,.18),smoothstep(.45,.88,dye.g))*hot*.92*flick;
		base*=vec3(.92,.88,.86);
	} else if(kind==18){
		// Crimson war banner wool + burnished brass trim.
		gloss=.08+.56*gold;
		radiance=dye*gold*.10;
		base*=.96;
	} else if(kind==19){
		// Glacial Cathedral faceted ice crystals + cold slate stone (calibrated anti-overexposure).
		float ice=smoothstep(.10,.32,dye.b-dye.r)*smoothstep(.40,.88,dye.b);
		float glint=.86+.14*sin(time*1.9+wp.x*2.1+lp.y*4.5);
		gloss=.22+.58*ice;
		float fres=pow(1.-abs(dot(NORMAL,VIEW)),2.6);
		radiance=dye*ice*(.16+fres*.24)*glint;
		base*=mix(vec3(.80,.84,.90),vec3(.88,.94,1.0),ice);
	} else if(kind==20){
		// Living Slime wet chitin + pulsing bioluminescent acid sacs.
		float acid=smoothstep(.12,.38,dye.g-dye.r*.68)*smoothstep(.36,.85,dye.g);
		float throb=.74+.26*sin(time*2.6+wp.x*1.7+lp.y*3.2);
		gloss=.44+.38*acid;
		radiance=dye*acid*.46*throb;
		base*=.86;
	} else if(kind==21 || kind==22 || kind==25 || kind==23 || kind==26){
		// Zot Sanctum obsidian, electrum gold & astral violet/cyan crystals (calibrated to AgX ref).
		float violet=smoothstep(.12,.36,dye.b-dye.g)*smoothstep(.36,.86,dye.r);
		float cyan=smoothstep(.14,.38,dye.b-dye.r)*smoothstep(.54,.92,dye.g);
		float gleam=.90+.10*sin(time*2.3+lp.y*3.6+wp.x*1.4);
		float raised=smoothstep(.10,.26,lp.y);
		gloss=.12+.24*gold+.10*max(violet,cyan);
		float core_gain=(kind==23)?.16:((kind==22 || kind==25)?.16:.12);
		radiance=dye*(gold*.022*gleam+(violet*.10+cyan*.18)*core_gain*gleam)*raised;
		float hi_c=max(base.r,max(base.g,base.b));
		base=base/(1.0+hi_c*(kind==26?1.18:.52));
		float lm=dot(base,vec3(.299,.587,.114));
		float desat=(kind==23 || kind==26)?.40:.30;
		base=mix(base,vec3(lm),desat)*((kind==23)?1.08:(kind==26?.98:.90));
		// Keep dark obsidian base slabs & nexus orb velvety readable like Cycles GI bounce.
		vec3 floor_min=(kind==23 || kind==26)?vec3(.140,.124,.172):vec3(.048,.044,.062);
		base=max(base,floor_min*mix(.78,1.0,age));
	} else if(kind==24){
		// BossHalo gilded crown radiance.
		gloss=.78;
		radiance=dye*(.38+.14*sin(time*3.2+lp.x*5.));
		seen=1.;
	}
	float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
	radiance+=vec3(.29,.37,.45)*rim*((kind>=17 && kind<=26)?.045:.176);
	ALBEDO=base*mix(vec3(.313,.408,.501),vec3(1.),seen);
	EMISSION=radiance*seen;
	METALLIC=gloss*.537;
	SPECULAR=.177+.19*gloss;
	ROUGHNESS=.863-.596*gloss;
}
