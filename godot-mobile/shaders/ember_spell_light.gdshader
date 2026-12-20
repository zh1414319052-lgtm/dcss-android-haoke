shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
varying flat int kind;
varying vec3 hue;
varying float opacity;
varying float moment;
varying float seed;

void vertex() {
	kind = int(floor(INSTANCE_CUSTOM.x * 32. + .25));
	moment = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z * 6.2831853;
	opacity = INSTANCE_CUSTOM.w;
	hue = COLOR.rgb;
}

float pen(float t, float w) {
	return 1. - smoothstep(w * .2, w, abs(t));
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	float t = moment;
	float l = 0.;
	float core = 0.;
	vec3 dye = hue;
	float r2 = dot(p,p);
	if (kind == 0) { // diffused nimbus
		float g = max(0.,1.-r2);
		l = g*g*(.248 + .74*exp(-8.*r2));
	} else if (kind == 1) { // four-point lens catch
		vec2 q=abs(p);
		float a = max(0.,1.-q.x-q.y);
		float ray = exp(-104.*q.x*q.y - 1.96*min(q.x,q.y));
		l = a*ray*1.72 + max(0.,1.-r2)*.182;
		core = a*a*ray;
	} else if (kind == 2) { // smooth ribbon segment, feathered across its width
		float h=max(0.,1.-p.x*p.x);
		float env=1.-smoothstep(.835,1.,abs(p.y));
		l=h*h*env;
		core=exp(-29.*p.x*p.x)*env*.467;
	} else if (kind == 3) { // cut needle, tail at bottom
		float j = max(0.,1.-abs(p.y)-abs(p.x));
		l=smoothstep(0.,.29,j);
		core=smoothstep(.04,.71,j);
	} else if (kind == 4) { // streamers of molten air rising from a single root
		float h=1.-UV.y;
		float f=seed-t*9.;
		float y=h*8.;
		float bend=.19*sin(y+f)*h+.128*sin(y*1.93+f*1.21)*h;
		float x=p.x-bend;
		float w=.72*sqrt(max(0.,1.-h))*smoothstep(.0,.13,h)+.02;
		w*=.837+.151*sin(y*2.2+f*2.23)+.091*sin(y*4.78+f*3.37+x*5.);
		float curl=abs(x+.083*sin(f*1.91+h*15.+abs(x)*6.));
		float soot=curl/max(.023,w);
		float tail=1.-smoothstep(.54,1.,h+.13*sin(x*8.+f));
		float foot=smoothstep(.012,.16,h);
		float knife=pen(soot-.87,.093);
		float heat=exp(-2.46*soot*soot);
		l=(heat*1.11+knife*.27)*tail*foot;
		core=(1.-smoothstep(.0,.27,soot))*foot*(1.-smoothstep(.07,.55,h))*.61;
		dye=mix(vec3(1.,.044,.0),vec3(1.,.56,.041),heat*(1.-h*.95));
	} else if (kind == 5) { // origami feather with little gold veins
		float y=p.y;
		float x=p.x-(1.-y*y)*.175;
		float vane=max(0.,1.-y*y);
		float d=abs(x)/max(.008,vane);
		float veins=pow(max(0.,sin(y*32.-abs(x)*6.-seed)),6.);
		float body=(1.-smoothstep(.6,.83,d))*smoothstep(.0,.32,vane);
		l=body*(.59+.24*veins+.2*step(.0,x));
		core=body*(.82*pen(x,.062)+.4*pen(d-.629,.09));
	} else if (kind == 6) { // travelling broken front and thin return wave
		float r=sqrt(r2);
		float angle=atan(p.y,p.x+.00009);
		float wave=sin(7.*angle+seed)+sin(15.*angle-t*7.+seed);
		float u=r-.725-.027*wave;
		float m=1.-smoothstep(.04,.23,abs(u));
		l=pen(u,.041)*.67 + m*m*.23+pen(u+.119,.016)*max(0.,cos(angle*3.-seed+t));
		core=pen(u,.015)*.61;
	} else if (kind == 7) { // branching ice, heat and corrosion lines
		float r=sqrt(r2);
		float a=atan(p.y,p.x+.00009)+seed;
		float f=a*4.5+.22*sin(r*17.+sin(a*3.))+.071*sin(r*39.);
		float trunk=abs(sin(f));
		float vein=pen(trunk,.05+.084*(1.-r));
		float branches=abs(sin(f*2.+sin(r*12.)*2.+r*17.));
		float body=smoothstep(.03,.14,r)*(1.-smoothstep(.44,1.,r));
		l=body*(vein+pen(branches,.084)*.73*(1.-trunk)+.135);
		core=body*vein*.46;
	} else if (kind == 8) { // crescent-shaped caustic
		float r=sqrt(r2);
		float band=sin(atan(p.y,p.x+.0001)+seed+t*3.);
		float v=clamp(.54+band*.56,0.,1.);
		float d=r-.81;
		l=v*pen(d,.012+v*v*.098)+v*pen(d+.093,.021)*.58+v*pen(d,.17)*.34;
		core=pen(d,.024)*v;
	} else if (kind == 9) { // floating bubbles
		float r=sqrt(r2);
		l=pen(r-.77,.142)*.69+pen(r,.84)*.16;
		core=pen(length(p-vec2(-.39,-.43)),.23)+pen(r-.83,.06)*max(0.,p.x);
	} else if (kind == 10) { // two-sided butterfly, with fine radial eyespots
		vec2 v=vec2(abs(p.x),p.y);
		float top=length((v-vec2(.48,-.296))*vec2(2.09,2.54));
		float bottom=length((v-vec2(.309,.306))*vec2(3.,2.94));
		float petal=min(top,bottom);
		float band=sin(atan(p.y,v.x+.038)*21.);
		l=(1.-smoothstep(.78,1.,petal))*(.73+.194*band);
		core=pen(petal-.647,.091)*.43+pen(petal,.31)*.74+pen(v.x,.043)*pen(p.y,.78);
	} else {
		float h=length(p);
		float s=abs(p.x+.115*sin(p.y*11.+seed)+.084*sin(p.y*19.+seed+t*3.));
		l=pen(h,1.)*(pen(s,.416)+pen(s,.13));
		core=pen(h,.854)*pen(s,.103);
	}
	ALBEDO=dye*l*1.09+core*(vec3(.63,.65,.69)+dye*.27);
	ALPHA=opacity;
}
