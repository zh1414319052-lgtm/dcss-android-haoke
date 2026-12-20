shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
varying vec3 hue;
varying float alpha;
varying float blink;
varying float cut;
varying float twist;
void vertex(){
	hue=COLOR.rgb;
	alpha=INSTANCE_CUSTOM.w;
	blink=INSTANCE_CUSTOM.y;
	twist=INSTANCE_CUSTOM.z;
	cut=UV.y;
}
void fragment(){
	vec3 n=normalize(NORMAL);
	if (!FRONT_FACING) n=-n;
	float reflection=abs(dot(n,normalize(vec3(-.66,.52,.73))));
	float rim=pow(max(0.,1.-abs(dot(n,VIEW))),1.54);
	float gleam=pow(reflection,12.)*.69;
	float shine=1.-smoothstep(.01,.055,abs(fract(cut*1.72+twist*.8-blink*1.15)-.45));
	float facet=clamp(.39+n.y*.27+n.x*.19+.3*reflection+.19*step(.4,UV.x),.02,1.);
	float glint=gleam+.139*shine+rim*.29+.37*pow(cut,6.);
	vec3 tri=vec3(UV2,1.-UV2.x-UV2.y);
	vec3 width=max(fwidth(tri),vec3(.001));
	vec3 b=1.-smoothstep(width*.14,width*1.27,tri);
	float edge=max(max(b.x,b.y),b.z);
	float moving=pow(max(0.,sin(11.3*cut-16.5*blink+twist)),7.);
	vec3 base=hue*(.22+.81*facet)+vec3(.0,.093,.092)*cut;
	base*=.74+.31*cut;
	vec3 veil=mix(hue,vec3(1.),.662);
	vec3 crown=veil*edge*(.127+.557*cut*cut+moving*.49);
	ALBEDO=base+vec3(glint*(.955+blink*.22))+crown+veil*.196*moving*facet;
	ALPHA=alpha*min(1.,.906+glint*.36);
}
