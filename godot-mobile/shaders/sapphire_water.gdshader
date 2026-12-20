shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D current_field : repeat_enable, filter_linear_mipmap;
uniform vec3 deep_col : source_color = vec3(0.035,0.085,0.135);
uniform vec3 bright_col : source_color = vec3(0.115,0.225,0.305);
uniform float emission_boost=0.06;
uniform float motion=1.0;
uniform sampler2D survey : repeat_disable, filter_linear;
uniform bool charted=false;

varying vec2 wp;
varying vec2 cell;
varying flat vec4 shore;
varying flat float view_state;
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	cell=VERTEX.xz/1.8;
	shore=mod(floor(floor(INSTANCE_CUSTOM.r*15.0+0.5)/vec4(1.0,2.0,4.0,8.0)),2.0);
	view_state=INSTANCE_CUSTOM.g;
	if (view_state<.1) VERTEX=vec3(0.);
}
uniform vec3 wake_a=vec3(0.,0.,2.);
uniform vec3 wake_b=vec3(0.,0.,2.);

float crest(vec2 p, vec3 wake) {
	if (wake.z>=0.83) return 0.;
	float radius=length(p-wake.xy);
	float front=radius-(.085+wake.z*1.93);
	float band=1.-smoothstep(.012,.093,abs(front));
	float trail=1.-smoothstep(.012,.052,abs(front+.197));
	return (band+.44*trail)*(1.-smoothstep(.08,.83,wake.z));
}

void fragment() {
	vec4 distances=vec4(cell.x,-cell.x,cell.y,-cell.y)+vec4(1.5)-shore;
	float edge=min(min(distances.x,distances.y),min(distances.z,distances.w));
	float sight=view_state;
	if (charted){
		vec2 at=(wp/1.8+0.5)/vec2(textureSize(survey,0));
		sight=mix(0.27,1.,smoothstep(0.29,0.99,texture(survey,at).g))*step(.11,view_state);
	}
	float t=TIME*motion;
	vec2 uv=wp*0.12;
	vec4 a=texture(current_field,uv*vec2(0.96,1.47)+t*vec2(0.008,0.017));
	vec4 b=texture(current_field,vec2(uv.y,-uv.x)*vec2(1.76,0.84)+vec2(0.021,-0.009)*t+0.054*(a.ga-0.5));
	vec2 tip=(a.ga+b.ag-1.0)*vec2(0.27,0.33)+(b.bb-a.bb)*0.092;
	vec4 bed=texture(current_field,uv+0.09*tip);
	float shallow=step(0.1,emission_boost);
	float ripple=sin(wp.x*8.8-wp.y*14.6+t*1.7+8.0*(a.g+b.a)+1.3*a.b);
	float reflectance=1.0-clamp(dot(VIEW,NORMAL),0.0,1.0);
	float caustic=(1.0-smoothstep(0.013,0.143,abs(a.r-b.r*0.61)))*smoothstep(0.42,0.85,bed.a);
	float glint=smoothstep(0.72,0.91,0.38*a.b+0.27*b.g+0.24*a.a+0.19*ripple);
	float depth=smoothstep(0.0,0.22,edge+0.043*(a.b-0.5));
	float surf=(1.0-smoothstep(0.013,0.047,abs(edge-0.054+0.025*ripple+0.082*(a.g-0.5))))*smoothstep(0.27,0.83,b.a);
	vec3 daylight=mix(vec3(0.034,0.115,0.23),vec3(0.055,0.305,0.332),shallow);
	vec3 tint=mix(deep_col,bright_col,0.26+0.47*bed.g+0.13*ripple);
	vec3 beneath=daylight*(0.26+bed.b*0.25+(0.29+0.38*shallow)*bed.g);
	vec3 shaft=vec3(0.10,0.48,0.55)*(caustic*(0.23+0.41*shallow)+0.21*tip.y);
	vec3 sky=vec3(0.31,0.55,0.65)*(reflectance*reflectance*0.74+glint*0.63+0.65*surf);
	float wake=(crest(wp,wake_a)+crest(wp,wake_b))*step(.8,view_state);
	sky+=vec3(.31,.68,.79)*wake*(.73+.27*a.b);
	ALBEDO=tint*sight;
	EMISSION=((beneath+shaft)*mix(0.48,1.0,depth)+sky)*sight;
	ROUGHNESS=0.28;
	SPECULAR=0.25;
	NORMAL_MAP=vec3(vec2(0.5)+tip,1.0);
}
