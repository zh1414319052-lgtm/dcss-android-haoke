// Moving dust above the ceiling hides preloaded tiles without covering the
// top of a discovered wall. The mask follows the camera's ground projection.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, blend_mix, depth_draw_never;
uniform sampler2D survey: filter_linear, repeat_disable;
uniform sampler2D cloud: filter_linear_mipmap, repeat_enable;
uniform float height=1.1;
varying vec3 wp;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec3 ray=wp-CAMERA_POSITION_WORLD;
	vec2 p=wp.xz+ray.xz*clamp((wp.y-height)/max(.01,-ray.y),0.,1.2);
	vec2 uv=p/1.8;
	float f=texture(cloud,uv*.119+vec2(TIME*.008,0.)).r;
	float g=texture(cloud,uv.yx*.246+vec2(TIME*.003,-TIME*.005)).r;
	float h=texture(cloud,uv*.039+vec2(0.,TIME*.003)).r;
	vec2 tsize=vec2(textureSize(survey,0));
	float m=texture(survey,(uv+.5+(vec2(f,g)-.5)*.55)/tsize).g;
	float visible=smoothstep(.003,.235,m);
	float mist=clamp(f*.48+g*.18+h*.62-.22,.0,1.);
	vec3 ambient=mix(vec3(.051,.061,.084),vec3(.144,.214,.298),mist*mist);
	vec3 outline=vec3(.058,.126,.169)*(.5+g)*max(0.,visible-.28);
	ALBEDO=ambient+outline;
	ALPHA=(1.-visible)*(.975-.17*mist);
}
