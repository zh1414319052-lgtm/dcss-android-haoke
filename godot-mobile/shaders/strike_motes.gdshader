shader_type spatial;
render_mode cull_disabled, blend_add, unshaded, depth_draw_never, shadows_disabled, fog_disabled;
varying vec3 tone;
varying float alpha;
varying float shape;
void vertex(){
	tone=COLOR.rgb;
	float t=INSTANCE_CUSTOM.x;
	shape=INSTANCE_CUSTOM.y;
	alpha=INSTANCE_CUSTOM.z*(1.-smoothstep(.49,1.,t));
	if(shape<.5)tone=mix(tone,vec3(1.,.933,.739),.55*(1.-t));
}
void fragment(){
	vec2 p=2.*UV-1.;
	float core=1.-smoothstep(.0,.77,abs(p.x));
	float halo=1.-smoothstep(.05,1.,abs(p.y));
	if(shape>.5){
		float d=abs(p.x)+abs(p.y)*.89;
		core=1.-smoothstep(.64,1.,d);
		halo=.64+.33*smoothstep(-.1,.2,p.x+p.y*.45);
	}
	ALBEDO=tone*(1.23+core*halo*.96);
	ALPHA=alpha*core*halo;
}
