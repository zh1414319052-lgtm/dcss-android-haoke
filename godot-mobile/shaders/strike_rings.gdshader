// One transparent batch for near-field combat. The material has no scene
// colour or depth readback and never disables depth testing against walls.
shader_type spatial;
render_mode cull_disabled, blend_add, unshaded, depth_draw_never, shadows_disabled, fog_disabled;
varying flat int kind;
varying float age;
varying float salt;
varying float energy;
varying vec3 shade;
void vertex(){
	kind=int(floor(INSTANCE_CUSTOM.x*32.0+.15));
	age=INSTANCE_CUSTOM.y;
	salt=INSTANCE_CUSTOM.z;
	energy=INSTANCE_CUSTOM.w;
	shade=COLOR.rgb;
}
float edge(float a,float w){
	float aa=max(.003,fwidth(a)*.654);
	return 1.-smoothstep(w-aa,w+aa,abs(a));
}
float polygon(vec2 p,float n,float a){
	float unit=6.2831853/n;
	float norm=atan(p.y,p.x)+a;
	return cos(floor(.5+norm/unit)*unit-norm)*length(p);
}
void fragment(){
	vec2 q=UV*2.-1.;
	float r=length(q);
	float fade=1.-smoothstep(.19,1.,age);
	float a=atan(q.y,q.x+.00014);
	float dr=1.-(1.-age)*(1.-age);
	float value=0.;
	float white=0.;
	float coat=1.-smoothstep(.831,1.,r);
	if(kind==0 || kind==1){
		// A glancing contact and a much heavier, fractured second rim.
		float A=a-salt*5.1;
		float flash=pow(abs(cos(A*2.)),19.)*.59+pow(abs(cos(A*3.+.73)),32.)*.39;
		float wave=.195+dr*.74;
		float cut=edge(r-wave,.014+fade*.012);
		value=pow(max(0.,1.-r),2.)*(1.-dr)*1.8+flash*max(0.,1.-r*1.1)*1.37*(1.-age);
		value+=cut*smoothstep(-.44,.88,sin(A*4.+age))*fade;
		if(kind==1) value+=.84*edge(r-wave*.77,.019)*abs(sin(A*3.1))*(1.-age);
		white=value*.397;
	}else if(kind==2){
		// Shield embossed in scrolling facets.
		float h=polygon(q,6.,.57);
		float ring=.34+.424*dr;
		float facets=edge(h-ring,.035)+edge(h-ring*.77,.009)*.76;
		float rim=max(0.,sin(a*3.+.4));
		white=facets*rim;
		value=facets*(.72+.36*rim)+.216*step(h,ring)*(.42+rim)+.39*edge(q.x+q.y*.37-.89*age+.56,.039)*step(h,ring);
	}else if(kind==3){
		// Bent wake behind a missed edge. No centre flash.
		float arc=q.y-(q.x*q.x*.474)-.57*(age-.76);
		value=.73*edge(arc,.019)*smoothstep(-.96,-.2,q.x)+.34*edge(arc+.142,.013);
		value*=smoothstep(-1.,.1,q.x+1.-age)*fade;
	}else if(kind==4){
		float radius=.295+.661*dr;
		float rays=pow(max(0.,cos(9.*a+salt)),26.);
		float slice=.25+.76*smoothstep(-.54,.68,cos(5.*a-.391));
		value=edge(r-radius,.029)*slice+edge(r-radius*.72,.009)*.46;
		value+=rays*(1.-smoothstep(.042,.31,abs(r-radius)))*.774;
	}else if(kind>=5 && kind<11){
		// Draw the school of magic around the casting hand/feet. The sigil
		// exists for a real spell_cast event only, never during aiming.
		int elem=kind-5;
		float n=elem==1?3.:(elem==2?6.:(elem==3?5.:(elem==4?8.:(elem==5?4.:7.))));
		float twist=age*1.5+salt;
		float line1=polygon(q,n,twist);
		float line2=polygon(q,n,-twist-.544);
		float gate=smoothstep(.0,.14,age);
		float wave=.26+.63*smoothstep(.0,.58,age);
		float ring=edge(r-.81,.014)+.69*edge(r-.857,.006);
		float marks=edge(r-.747,.039)*smoothstep(.72,.98,cos(n*5.*a+twist));
		float weave=edge(line1-.55,.012)+edge(line2-.51,.009);
		float stars=pow(max(.0,cos(n*a+twist)),14.);
		value=gate*(ring+weave*.66+.92*marks+stars*edge(r-.81,.097));
		value+=edge(r-wave,.033)*(1.-age)*.75;
		white=.58*stars+.115;
		fade=smoothstep(.0,.143,age)*(1.-smoothstep(.46,1.,age));
	}else if(kind>=11 && kind<=16){
		int elem=kind-11;
		float ring=.153+.74*dr;
		float turn=a-.786*age;
		if(elem==1){
			float tongues=sin(turn*6.+r*4.+cos(turn*8.+r*7.-age*6.))*.127;
			float raw=abs(r-ring+tongues*.576);
			value=(1.-smoothstep(.01,.163,raw))*(.73+.24*sin(11.*turn+7.*age));
			value+=.62*edge(r-ring*.7+tongues,.028);
			white=.58*edge(raw,.052);
		}else if(elem==2){
			float u=cos(floor(.5+turn/.523599)*.523599-turn)*r;
			float shard=pow(max(.0,cos(6.*turn)),17.);
			value=edge(u-ring*.761,.025)+shard*(1.-smoothstep(.058,.43,abs(r-ring*.72)));
			value+=.58*edge(polygon(q,3.,age)-ring*.454,.014);
			white=shard;
		}else if(elem==3){
			float pool=ring+.065*sin(5.*turn+.52*sin(turn*7.));
			value=edge(r-pool,.025)+.62*edge(r-pool*.78,.01);
			value+=.27*(1.-smoothstep(.03,.34,abs(r-pool)));
		}else if(elem==4 || elem==0){
			float bolt=.075*sin(7.*a+age)+.038*sin(17.*a+salt)+.017*cos(33.*a+age*3.);
			value=edge(r-ring+bolt,.019)+.54*edge(r-ring*.61-bolt,.01);
			value+=pow(abs(cos(4.*turn)),36.)*(1.-smoothstep(.17,.77,r));
			white=value*.69;
		}else{
			float dark=sin(3.*turn+age*4.+r*6.);
			value=smoothstep(.67,.998,dark)*(1.-smoothstep(.08,.361,abs(r-ring)))+.61*edge(r-ring,.021);
		}
		value+=.65*pow(max(0.,1.-r),1.71)*(1.-age);
	}else if(kind==17){
		float phase=fract(salt+age*1.5);
		float wisp=sin(phase*6.283+q.y*4.)*.13;
		float fragment0=1.-smoothstep(.031,.37+q.y*.28,abs(q.x-wisp));
		value=fragment0*(1.-smoothstep(.0,.876,r))+.29*edge(r-.35-.446*dr,.015);
		white=smoothstep(.13,.68,q.y);
	}else if(kind==18){
		// An eight-point compass with moving inlaid ticks. The centre is
		// left open for the character, including from directly above.
		float t=smoothstep(0.,.39,age);
		float tilt=a-.21*t;
		float spread=.48+.232*t;
		float rim=edge(r-spread,.012)+.75*edge(r-spread-.079,.006);
		float filigree=smoothstep(.49,.86,cos(48.*tilt-4.*age))*edge(r-spread-.042,.021);
		float tooth=pow(max(0.,cos(8.*tilt)),17.);
		float needles=(.26+.74*tooth)*edge(r-spread+.09-.197*tooth,.017);
		float facets=abs(polygon(q,4.,-.215*t)-.502)-.065;
		float weave=edge(facets,.012)*(.55+.3*sin(8.*tilt));
		value=rim+.84*filigree+needles+weave+tooth*edge(r-spread,.124)*.637;
		white=.24+.65*tooth;
		fade=smoothstep(0.,.11,age)*(1.-smoothstep(.45,1.,age));
	}else if(kind==19){
		vec2 d=abs(q);
		float cross0=pow(1.-clamp(min(d.x*1.24,d.y)*6.,0.,1.),3.);
		float flare=pow(1.-clamp(d.x+d.y,0.,1.),2.);
		value=cross0*(1.-smoothstep(.02,.92,r))+1.21*flare+.19*edge(r-.23-.38*dr,.014);
		white=flare+.32;
		fade=smoothstep(0.,.19,age)*(1.-smoothstep(.24,1.,age));
	}else if(kind==20){
		// CLAW_REND: 3 parallel curved razor claw gashes sweeping cleanly across impact!
		float sweep=smoothstep(-1.05,1.05,q.x+(1.-dr*1.65)*1.15);
		float tail=1.-smoothstep(-1.05,1.05,q.x+(1.-dr*1.65)*1.15-1.35);
		float mask=sweep*tail*(1.-smoothstep(.68,.96,abs(q.x)));
		float curve=q.y-q.x*q.x*.28;
		float g0=edge(curve+.34,.028+fade*.018)*(1.-smoothstep(.45,.90,abs(q.x+.06)));
		float g1=edge(curve,.038+fade*.022)*(1.-smoothstep(.58,.96,abs(q.x)));
		float g2=edge(curve-.34,.028+fade*.018)*(1.-smoothstep(.45,.90,abs(q.x-.06)));
		float core_g=edge(curve,.014)*mask+edge(curve+.34,.010)*mask+edge(curve-.34,.010)*mask;
		value=(g0+g1*1.25+g2)*mask*1.35;
		white=core_g*.85;
	}else if(kind==21){
		// FANG_BITE: Upper & lower serrated jaw arcs snapping shut with twin sharp fangs!
		float close_y=mix(.46,.04,smoothstep(.0,.42,age));
		float up_arc=q.y-(close_y+.24-q.x*q.x*.46);
		float dn_arc=q.y-(-close_y-.24+q.x*q.x*.46);
		float jaw_w=1.-smoothstep(.58,.86,abs(q.x));
		float jaws=(edge(up_arc,.032)+edge(dn_arc,.032))*jaw_w;
		// 4 sharp triangular fangs (2 upper pointing down, 2 lower pointing up)
		float fx=abs(abs(q.x)-.30);
		float fang_up=step(q.y,close_y+.20)*step(close_y-.20,q.y)*step(fx,(q.y-(close_y-.20))*.34);
		float fang_dn=step(-close_y-.20,q.y)*step(q.y,-close_y+.20)*step(fx,((-close_y+.20)-q.y)*.34);
		float fang_s=clamp(fang_up+fang_dn,0.,1.);
		float snap=smoothstep(.25,.48,age)*(1.-smoothstep(.48,.92,age));
		float burst=pow(max(0.,1.-r*1.5),2.4)*snap*1.5;
		value=jaws*1.25+fang_s*1.55+burst;
		white=fang_s*.92+burst*.65;
	}else if(kind==22){
		// PIERCE_THRUST: Razor directional lance + twin foreshortened Mach shock cones!
		float head_x=mix(-.75,.72,dr);
		float behind=smoothstep(head_x+.12,head_x-.05,q.x)*smoothstep(-.96,-.35,q.x);
		float taper=mix(.016,.072,clamp((q.x+1.)/(head_x+1.15),0.,1.));
		float lance=(1.-smoothstep(taper*.45,taper*1.8,abs(q.y)))*behind;
		float tip=pow(max(0.,1.-length(vec2((q.x-head_x)*1.8,q.y*3.2))),2.2)*(1.-age*.65);
		// Two compressed vertical shockwave rings along shaft
		float r1=edge(length(vec2((q.x-(head_x-.22))*2.8,q.y*.95))-(.26+.34*dr),.026);
		float r2=edge(length(vec2((q.x-(head_x-.52))*3.2,q.y*1.25))-(.18+.28*dr),.020);
		value=lance*1.45+tip*1.8+(r1+r2*.85)*fade;
		white=tip+lance*.65;
	}else if(kind==23){
		// HEAVY_QUAKE: Ground-projected radial stone-shatter crack web + thick seismic shockwave!
		float ring=.24+.68*dr;
		float shock=edge(r-ring,.048)+.72*edge(r-ring*.72,.022);
		float ang7=a*7.+salt*6.283;
		float jag=sin(r*19.+salt*11.)*.32;
		float cracks=pow(abs(cos(ang7*.5+jag)),22.)*smoothstep(.08,.22,r)*(1.-smoothstep(ring*.85,ring+.12,r));
		float crater=pow(max(0.,1.-r*1.7),2.2)*(1.-age*.75);
		value=shock*1.15+cracks*1.45+crater*1.35;
		white=crater*.85+shock*.35;
	}else if(kind==24){
		// AXE_CLEAVE: Broad asymmetric dual-edge molten crescent blade sweep!
		float outer=length(q-vec2(-.12,.0));
		float inner=length(q-vec2(-.34,.0));
		float crescent=smoothstep(.88,.76,outer)*smoothstep(.50,.66,inner);
		float arc_mask=smoothstep(-.22,.45,cos(a-(dr-.45)*1.4));
		float razor=edge(outer-.80,.028)*arc_mask;
		float embers=smoothstep(.45,.92,sin(a*18.+r*12.-age*9.))*crescent*.55;
		value=(crescent*1.15+razor*1.55+embers)*arc_mask;
		white=razor*.92+crescent*.35;
	}else if(kind==25){
		// ACID_SPLASH: Organic boiling multi-lobed caustic splatter + flying acid droplets!
		float wobble=.12*sin(a*5.+salt*6.28+age*4.)+.07*cos(a*9.-age*6.);
		float rad=.20+.58*dr+wobble;
		float rim=edge(r-rad,.042)+.55*smoothstep(.08,.0,r-rad)*.65;
		float drops=0.;
		for(int k=0;k<6;k++){
			float ak=float(k)*1.0472+salt*4.1;
			vec2 dp=vec2(cos(ak),sin(ak))*(.26+.58*dr+float(k%2)*.10);
			drops+=1.-smoothstep(.05,.12,length(q-dp));
		}
		float bubble=edge(r-(.12+.22*dr+wobble*.5),.024);
		value=rim*1.1+drops*1.25+bubble*.85;
		white=drops*.45+bubble*.55;
	}else if(kind==26){
		// GHOST_CHILL: 6-pointed crystalline frost-shard star nova + spiralling chill wisps!
		float turn=a+age*.65+salt*3.14;
		float rad=.22+.64*dr;
		float hex=polygon(q,6.,turn);
		float rays=pow(max(0.,cos(turn*3.)),14.)*(1.-smoothstep(.05,rad+.14,r));
		float barbs=edge(hex-rad*.72,.024)+.75*edge(hex-rad*.44,.016);
		float chill_ring=edge(r-rad,.028)*(.55+.45*sin(turn*6.-age*8.));
		value=rays*1.45+barbs*1.2+chill_ring*.95;
		white=rays*.88+barbs*.45;
	}else if(kind==27){
		// ARCANE_VORTEX: Counter-spinning inscribed hexagram + segmented rune halo + star core!
		float t1=age*2.2+salt*6.28;
		float rad=.28+.56*dr;
		float tri1=edge(polygon(q,3.,t1)-rad*.56,.024);
		float tri2=edge(polygon(q,3.,-t1+1.0472)-rad*.56,.024);
		float runes=edge(r-rad,.032)*(.42+.58*smoothstep(.15,.75,cos(a*12.+t1*2.)));
		float core=pow(max(0.,1.-r*2.2),2.5)*1.4;
		value=(tri1+tri2)*1.2+runes*1.15+core;
		white=core*.9+(tri1+tri2)*.42;
	}else if(kind==28){
		// PALM_IMPACT: Crisp twin concentric air-compression qi rings + radial pressure streaks!
		float r_out=.24+.68*dr;
		float r_in=.14+.46*smoothstep(.08,1.,age);
		float ring1=edge(r-r_out,.034);
		float ring2=edge(r-r_in,.022);
		float wind=pow(abs(cos(a*4.+salt*3.14)),20.)*smoothstep(r_in,r_out,r)*(1.-smoothstep(r_out,r_out+.08,r));
		float center_pop=pow(max(0.,1.-r*2.6),2.0)*(1.-age);
		value=ring1*1.35+ring2*1.10+wind*.85+center_pop*1.2;
		white=ring1*.75+center_pop*.85;
	}else if(kind==29){
		// BREATH_CONE: Expanding directional 68-degree flame/frost/shadow breath wave cone!
		vec2 p=q-vec2(-.82,0.);
		float dist=length(p);
		float ang=atan(p.y,p.x);
		float cone=1.-smoothstep(.42,.64,abs(ang));
		float front=.22+1.42*dr;
		float wave_edge=1.-smoothstep(.04,.34,abs(dist-front+sin(ang*9.+age*10.)*.08));
		float body_fill=smoothstep(.05,.24,dist)*(1.-smoothstep(front-.06,front+.12,dist));
		float streaks=.55+.45*sin(ang*16.+dist*8.-age*14.);
		value=(body_fill*.72*streaks+wave_edge*1.35)*cone;
		white=wave_edge*cone*.75;
	}
	float power=kind<2 ? 1.058 : (kind>=20 ? 1.24 : (kind>=11 ? 1.067 : 1.19));
	ALBEDO=mix(shade,vec3(1.,.987,.891),clamp(white*.76,0.,.62))*power;
	ALPHA=clamp(value*fade*energy*coat,0.,1.);
}
