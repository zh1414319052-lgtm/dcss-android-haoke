shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform int region=0;
varying vec2 radial;
varying vec3 tint;
varying float intensity;
varying float age;
varying float seed;
void vertex(){
	radial=VERTEX.xz*2.;
	tint=COLOR.rgb;
	intensity=INSTANCE_CUSTOM.z;
	age=INSTANCE_CUSTOM.x;
	seed=INSTANCE_CUSTOM.y;
}
void fragment(){
	vec2 p=radial;
	float d=length(p);
	float edge=clamp(1.-d,0.,1.);
	float glow=edge*edge*(.265+.735*edge);
	float value=glow*.51;
	if(region==4){
		vec2 bank=p*vec2(1.1,.786);
		float r=length(bank);
		float wave=sin(r*32.+age*21.+seed*3.5)*.5+.5;
		float ripple=smoothstep(.71,1.,wave)*(1.-smoothstep(.34,.92,d));
		value+=ripple*(.15+.52*max(0.,-p.y))*smoothstep(.13,.41,d);
	} else if(region==1) {
		value+=glow*.4;
	} else if(region==5){
		float division=abs(fract(atan(p.y,p.x+.00001)*5.092958)-.5);
		float ticks=(1.-smoothstep(.053,.131,division))*(1.-smoothstep(.039,.113,abs(d-.642)));
		value+=ticks*.535;
	} else if(region==2) {
		value*=1.62;
	}
	// Send the attenuated contribution to additive blending directly.
	float energy=intensity*value;
	if (!(energy>.003) || d>=.98) discard;
	ALBEDO=tint*min(.56,energy);
	ALPHA=1.;
}
