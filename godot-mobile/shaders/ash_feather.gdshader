// A pair of gilded feather inlays. Only a remembered, currently visible floor
// gets a mesh. Its front is set once at arrival and it stays in world space.
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, blend_add, fog_disabled;
uniform float life = 0.;
uniform float gain = 0.;
uniform float motion = 1.;
varying float glint;

void vertex(){
	float drift=UV2.x;
	float seed=UV2.y;
	float wave=life*2.64-seed*3.91;
	if(drift>.5){
		float t=fract(life*.67+seed);
		VERTEX.y+=.69*t;
		VERTEX.x+=sin(t*4.3+seed*22.)*.115;
		VERTEX.z+=cos(t*2.9+seed*12.)*.075;
		glint=motion*(1.-t)*smoothstep(.0,.16,t);
	}else{
		float rise=smoothstep(.0,1.,life)*motion;
		float unfurl=mix(.90,.43+rise*.66,motion);
		VERTEX.y=VERTEX.y*unfurl+.156*rise*(.91+.52*sin(wave))*UV.x;
		VERTEX.x*=mix(.89,.65+.35*rise,motion);
		glint=.76+.24*(1.-motion)+motion*(.19*sin(wave+UV.x*3.)+.21*pow(max(.0,cos(life*4.2-UV.x*4.6)),5.));
	}
}
void fragment(){
	float edge=abs(UV.y*2.-1.);
	float shine=1.-smoothstep(.0,.56,edge);
	vec3 c=mix(COLOR.rgb,vec3(1.,.870,.528),shine*(.69-.41*UV.x));
	ALBEDO=c*1.14;
	ALPHA=clamp(gain*glint*(1.-smoothstep(.52,1.,edge))*COLOR.a,0.,1.);
}
