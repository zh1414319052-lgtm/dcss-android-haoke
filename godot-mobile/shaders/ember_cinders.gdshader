shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform float motion=1.0;
varying vec3 glow;
varying float weight;

void vertex() {
	float seed=INSTANCE_CUSTOM.z*29.3+VERTEX.x*21.0;
	float life=fract((TIME*0.33+seed)*motion);
	vec3 center=VERTEX+vec3(0.15*sin(seed+life*4.7),-0.06+1.36*life,-life*0.32);
	vec4 pos=MODELVIEW_MATRIX*vec4(center,1.0);
	float peak=sin(3.14159*life);
	float live=motion*step(0.8,INSTANCE_CUSTOM.g)*step(0.6,INSTANCE_CUSTOM.r);
	pos.xy+=(UV-0.5)*vec2(0.095,0.158)*peak*live;
	POSITION=PROJECTION_MATRIX*pos;
	glow=mix(vec3(1.,0.69,0.15),vec3(1.,0.16,0.01),life);
	weight=peak*live;
}

void fragment() {
	float radius=length(2.0*UV-1.0);
	float point=1.0-smoothstep(0.08,0.44,radius);
	float aura=1.0-smoothstep(0.08,1.0,radius);
	ALBEDO=glow;
	ALPHA=weight*(point+0.29*aura);
}
