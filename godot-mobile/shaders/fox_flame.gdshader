shader_type spatial;
render_mode unshaded,cull_back,blend_add,depth_draw_never;
uniform float phase=0.;
uniform float body=1.;
uniform vec3 hearth:source_color=vec3(1.,.32,.035);
varying float heat;
void vertex() {
	float t=TIME*5.2+phase;
	float u=clamp((VERTEX.y+.5),.0,1.);
	float s=(1.18-u*.84)*(1.+.12*cos(7.3*u-t*1.7));
	vec2 wiggle=vec2(sin(t-u*6.4)+.43*sin(u*10.-t*2.1),cos(u*6.-t*.82));
	VERTEX.xz=VERTEX.xz*(s*.76)+wiggle*u*u*.136;
	VERTEX.y=(u-.45)*(1.+.22*cos(t+u*3.14))+.04*cos(t);
	heat=u;
}
void fragment() {
	float rim=pow(max(.0,dot(VIEW,NORMAL)),.72);
	float flick=(.91+.09*sin(TIME*6.83+phase-heat*2.3));
	ALBEDO=mix(vec3(1.,.87,.49),hearth,smoothstep(.08,.56,heat+.15*(1.-body)))*1.33*flick;
	ALPHA=(.17+.68*rim)*(1.-smoothstep(.64,1.,heat))*body;
}
