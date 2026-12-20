shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float travel = 0.;
varying float heat;

// NORMAL carries the local tangent. Extrude towards the viewer in eye space,
// retaining world depth and a readable width at the longest tactical zoom.
void vertex(){
	vec4 eye=MODELVIEW_MATRIX*vec4(VERTEX,1.);
	vec2 along=(MODELVIEW_MATRIX*vec4(NORMAL,0.)).xy;
	vec2 side=normalize(vec2(-along.y,along.x)+vec2(.00001,.00003));
	float width=clamp(-eye.z*.012,.074,.342)*COLOR.r;
	eye.xy+=side*(UV.y*2.-1.)*width;
	POSITION=PROJECTION_MATRIX*eye;
	heat=COLOR.g;
}
void fragment(){
	float y=abs(UV.y*2.-1.);
	float spine=1.-smoothstep(.056,.232,y);
	float bloom=(1.-y)*(1.-y);
	float head=travel*1.34-UV.x;
	float power=smoothstep(-.04,.064,head)*(1.-smoothstep(.39,1.35,head));
	power*=.80+.20*sin(17.*travel-4.*UV.x);
	vec3 bright=vec3(.93,1.,1.)*spine+vec3(.048,.50,1.)*bloom*1.22;
	ALBEDO=bright*power*heat;
	ALPHA=.998;
}
