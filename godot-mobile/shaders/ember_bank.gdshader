shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert, specular_schlick_ggx;
uniform sampler2D current_field : repeat_enable, filter_linear_mipmap;
uniform float motion=1.0;

varying vec3 p;
varying vec3 local;
varying flat vec3 tide;
void vertex() {
	p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	local=VERTEX;
	tide=INSTANCE_CUSTOM.rgb;
	if (tide.g<.1) VERTEX=vec3(0.);
}
void fragment() {
	vec4 mineral=texture(current_field,p.xz*0.48+p.y*vec2(0.22,0.39));
	float exposed=1.0-smoothstep(-0.22,0.09,local.z+local.y*0.54);
	float dark=0.31+0.42*mineral.g+0.24*mineral.b+0.23*tide.z;
	float hot=0.78+0.13*sin(motion*TIME*1.24+p.x*2.74-p.z*1.04)+0.08*mineral.b;
	float dust=0.38*(1.0-smoothstep(0.01,0.083,mineral.r))*exposed;
	vec3 stone=mix(vec3(0.079,0.124,0.16),vec3(0.118,0.081,0.092),tide.x)*dark;
	vec3 bounce=mix(vec3(0.05,0.19,0.24),vec3(0.89,0.21,0.034),tide.x);
	float lip=(0.042+0.23*exposed+exposed*exposed*0.35+dust)*hot;
	ALBEDO=stone*tide.y;
	ROUGHNESS=0.69;
	SPECULAR=0.19;
	EMISSION=(stone*0.37+bounce*lip)*tide.y;
}
