shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform vec3 silk:source_color=vec3(.68,.06,.097);
uniform vec3 lining:source_color=vec3(.274,.028,.048);
uniform vec3 motion=vec3(0.);
uniform float run=0.;
uniform float spell=0.;
uniform float flight=1.;
uniform float arcane=0.;
uniform vec4 tailored=vec4(.15,.56,.16,1.);
uniform bool clamped=false;
uniform float crest=0.;
uniform float air=0.;
varying float fold;
varying vec3 wp;

void vertex(){
	float u=UV.x*2.-1.;
	float v=UV.y;
	float free_edge=v*v;
	float wake=air*(3.1+run*.8)-v*5.+u*2.2;
	float flutter=.5*sin(wake)+.3*sin(wake*1.8+u)+.2*cos(wake*.78+u*4.);
	flutter*=flight;
	vec3 q=VERTEX;
	float drop=tailored.x-q.y;
	float release=clamped?smoothstep(tailored.y-.055*tailored.w,tailored.y+.483*tailored.w,drop):smoothstep(.01,.26,drop);
	q.x+=release*free_edge*(motion.x+flutter*(.061+.073*run));
	q.z-=release*v*(max(motion.z,0.)+.034*flutter);
	q.y+=release*v*v*(motion.y+.026*flutter);
	if(clamped){
		// Test AFTER lift. Even the highest airborne fold stays on the
		// wearer side of the entire case, including at the lower corners.
		float clearance=max(0.,tailored.x-q.y-tailored.y+.011*tailored.w);
		q.z=max(q.z,-tailored.z+.003*tailored.w-2.2*clearance*clearance);
	}
	VERTEX=q;
	fold=sin(10.*u+v*.62+flutter*.46);
	wp=(MODEL_MATRIX*vec4(q,1.)).xyz;
}

float trim_line(float d,float w) {
	float factor=clamp(fwidth(d)*.61,.001,.061);
	return 1.-smoothstep(w-factor,w+factor,abs(d));
}
void fragment(){
	vec3 normal=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if(dot(normal,VIEW)<0.)normal=-normal;
	NORMAL=normal;
	float u=abs(UV.x-.5)*2.;
	float v=UV.y;
	float face=smoothstep(.08,.35,v);
	vec3 material=mix(lining,silk,.45+.41*face+.127*sin(fold*1.6));
	material*=.76+.235*max(0.,normal.y+normal.z*.5)+.06*fold;
	float seam=min(min(UV.x,1.-UV.x),min(v,1.-v));
	float braid=trim_line(seam-.031,.013)+.62*trim_line(seam-.069,.005);
	float diamond=abs(fract((UV.x-.5)*8.+.5)-.5);
	braid+=trim_line(diamond*.136+abs(v-.846)-.045,.008)*step(u,.835);
	vec2 p=(UV-.5)*vec2(1.,.94);
	float a=atan(p.y,p.x)+.15*arcane;
	float d=length(p);
	float spikes=pow(max(0.,cos(a*8.)),4.);
	float longray=pow(max(0.,cos(a*4.)),8.);
	float star=1.-smoothstep(.068,.091,d-spikes*.088-longray*.056);
	float ring=trim_line(d-.171,.009)+trim_line(d-.234,.006)*step(.18,cos(a*8.));
	braid=max(braid,max(ring,star));
	braid+=trim_line(u+abs(v-.49)*1.73-.694,.012)*smoothstep(.41,.64,u);
	float gem=1.-smoothstep(.034,.051,d);
	float gold=clamp(braid,0.,1.);
	vec3 thread=vec3(.93,.582,.164)*(.96+.104*sin(wp.x*8.+wp.z*4.+TIME*2.1));
	vec3 color=mix(material,thread,gold);
	ALBEDO=mix(color,vec3(.097,.64,.867),gem);
	EMISSION=material*vec3(.37,.19,.31)+thread*gold*.356+gem*vec3(.32,.78,1.);
	float stitch=smoothstep(.21,.92,sin(8.*v+TIME*9.2));
	EMISSION+=mix(vec3(.9,.34,.123),vec3(.233,.564,1.),arcane)*spell*gold*(.47+.48*stitch);
	ROUGHNESS=mix(.699,.34,gold);
	METALLIC=gold*.51;
	SPECULAR=.26;
}
