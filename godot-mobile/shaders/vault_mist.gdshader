shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
varying vec3 world;
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 p=world.xz*.039;
	float a=texture(cloud,p+vec2(TIME*.004,0.)).r;
	float b=texture(cloud,p.yx*1.86+vec2(0.,-TIME*.0054)).g;
	float depth=smoothstep(0.,28.,length(VERTEX));
	ALBEDO=mix(vec3(.031,.037,.058),vec3(.116,.181,.226),clamp(a*.65+b*.5,.0,1.)*(1.-.36*depth));
}
