shader_type canvas_item;
render_mode unshaded;
void fragment(){
	vec2 rel=SCREEN_UV-vec2(.5,.43);
	vec3 hall=texture(TEXTURE,UV).rgb;
	float rad=length(rel*vec2(2.06,1.3));
	float dim=.31*smoothstep(.21,.82,rad);
	dim+=.61*(1.-smoothstep(.05,.32,SCREEN_UV.y));
	dim+=.54*smoothstep(.50,.92,SCREEN_UV.y);
	float glow=(1.-smoothstep(.0,.21,rad))*(.79+.21*sin(TIME*1.74));
	COLOR=vec4(mix(hall,vec3(.007,.016,.036),clamp(dim,.0,.92))+glow*vec3(.026,.087,.105),1.);
}
