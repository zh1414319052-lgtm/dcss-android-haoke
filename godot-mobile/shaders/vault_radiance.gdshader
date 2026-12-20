shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.,.58,.17);
uniform float energy = 1.;
uniform bool beam=false;
uniform float phase=0.;
void vertex(){
	MODELVIEW_MATRIX=VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	if (beam) {VERTEX.x+=VERTEX.y*.43;}
}
void fragment(){
	vec2 p=UV*2.-1.;
	float a=0.;
	if(beam){
		float h=1.-UV.y;
		float s=p.x/(.52+h*.62);
		float pulse=sin(s*19.+TIME*.6)*.12+sin(s*51.+TIME*.45)*.053;
		a=(1.-smoothstep(.02,1.,abs(s)))*smoothstep(.0,.14,h)*(1.-smoothstep(.41,1.,h))*(.78+pulse);
	}else{
		float r=length(p);
		a=max(0.,1.-r);
		a=a*a*(.47+.57*a);
		a*=.94+.06*sin(TIME*5.5+phase);
	}
	// Additive passes on the GLES compatibility renderer do not always
	// weight RGB by source alpha. Shape the light in RGB itself.
	float q=clamp(energy*a,0.,.95);
	ALBEDO=tint*q;
	ALPHA=.999;
}
