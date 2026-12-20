// Transparent stone keeps line of sight. Dark ribs differentiate the pane
// from an open corridor and keep light from stacking on contact faces.
shader_type spatial;
render_mode cull_back, unshaded, blend_mix, depth_draw_never;
uniform sampler2D survey: filter_linear, repeat_disable;
uniform sampler2D grain: filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying vec2 square;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	square=MODEL_MATRIX[3].xz/1.8;
}
void fragment(){
	vec2 resolution=vec2(textureSize(survey,0));
	vec3 mask=texture(survey,(square+.5)/resolution).rgb;
	if(mask.g<.01)discard;
	float top=step(.56,abs(wn.y));
	if(top<.5 && texture(survey,(square+.5+wn.xz)/resolution).b>.83)discard;
	vec2 p=UV-.5;
	float outside=max(abs(p.x),abs(p.y));
	float border=smoothstep(.463,.486,outside);
	float inner=1.-smoothstep(.0,.008,abs(outside-.433));
	float arch=abs(length(vec2(abs(p.x)+.20,p.y+.04))-.485);
	float trace=1.-smoothstep(.003,.016,arch);
	float brass=max(trace*smoothstep(.13,.39,p.y),inner)*.74;
	float stone=texture(grain,wp.xz*.31+wp.y*.33).r;
	float reflected=pow(1.-abs(dot(VIEW,NORMAL)),2.);
	float lattice=(1.-smoothstep(.008,.018,abs(abs(p.x)*.93+abs(p.y)-.418)))*.56;
	vec3 tint=mix(vec3(.058,.177,.225),vec3(.245,.46,.5),stone+reflected*.26);
	tint+=lattice*vec3(.115,.244,.278);
	tint=mix(tint,vec3(.784,.592,.302),brass);
	tint=mix(tint,vec3(.059,.105,.146),border);
	tint*=.53+.47*mask.g;
	ALBEDO=tint;
	ALPHA=clamp(.22+.11*stone+.16*top+lattice*.37+.88*border+brass*.58,.19,.89);
}
