shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 shade:source_color=vec4(1.);
uniform bool colored=false;
varying float fade;
void vertex(){
	vec2 sc=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	VERTEX.xy*=sc*2.4;
	fade=smoothstep(.48,2.32,-MODELVIEW_MATRIX[3].z);
}
void fragment(){
	vec2 d=UV*2.-1.;
	float r=length(d);
	float core=1.-smoothstep(.12,.45,r);
	float glow=1.-smoothstep(.0,1.,r);
	float star=(1.-smoothstep(.018,.11,min(abs(d.x),abs(d.y))))*glow;
	vec4 tint=colored?COLOR:shade;
	float amount=clamp((core+.46*glow*glow+.53*star)*tint.a*fade,0.,1.);
	ALBEDO=tint.rgb*amount;
	ALPHA=.999;
}
