shader_type spatial;
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D complexion:source_color,filter_linear_mipmap,repeat_disable;
uniform bool winter=false;
uniform bool copper=false;
varying vec4 local_paint;
varying vec3 surface;
void vertex(){
	float id=UV2.x;
	float painting=step(16.5,id);
	float metal=step(4.5,id)*(1.-step(5.5,id));
	float gem=step(6.5,id)*(1.-step(7.5,id));
	local_paint=vec4(COLOR.rgb,painting*UV2.y);
	surface=vec3(metal,gem,painting);
}
void fragment(){
	vec3 n=normalize(NORMAL);
	if(!FRONT_FACING)n=-n;
	NORMAL=n;
	vec3 dye=texture(complexion,UV,-.28).rgb;
	vec3 falloff=mix(vec3(.941,.857,.803),vec3(.879,.789,.811),float(winter));
	if(copper)falloff=vec3(.81,.772,.756);
	vec3 base=mix(local_paint.rgb,local_paint.rgb*falloff,1.-surface.x-surface.y);
	vec3 color=mix(base,dye,local_paint.a);
	float glaze=surface.x;
	float stone=surface.y;
	float skin=1.-glaze-stone;
	float rim=pow(1.-clamp(dot(n,VIEW),.0,1.),2.);
	ALBEDO=color*(1.-.107*skin);
	METALLIC=.661*glaze+.27*stone;
	ROUGHNESS=.724-.445*glaze-.54*stone;
	SPECULAR=.163+.32*glaze+.43*stone;
	EMISSION=color*(.259+.193*stone)+sqrt(color)*rim*.076*vec3(.6,.835,1.);
}
