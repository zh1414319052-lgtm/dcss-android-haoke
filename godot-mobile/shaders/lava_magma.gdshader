shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_lambert, specular_schlick_ggx;

// The lookup stores four independent, periodic scalar fields. World coordinates
// carry the pattern across cell boundaries. Only the melt below the raft drifts.
uniform sampler2D current_field : repeat_enable, filter_linear_mipmap;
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

void fragment() {
	vec4 distances=vec4(cell.x,-cell.x,cell.y,-cell.y)+vec4(1.5)-shore;
	float edge=min(min(distances.x,distances.y),min(distances.z,distances.w));
	float sight=view_state;
	if (charted){
		vec2 at=(wp/1.8+0.5)/vec2(textureSize(survey,0));
		sight=mix(0.27,1.,smoothstep(0.29,0.99,texture(survey,at).g))*step(.11,view_state);
	}
	float t=TIME*motion;
	vec2 uv=wp*0.113;
	vec4 flow=texture(current_field,uv*0.773+vec2(0.0038,-0.0072)*t);
	vec4 rock=texture(current_field,uv+0.011*(flow.ag-0.5));
	vec4 loss=texture(current_field,vec2(uv.y,-uv.x)*2.24+0.041*(rock.ag-0.5)+vec2(0.008,0.006)*t);
	float shore_fade=smoothstep(-0.04,0.20,edge+(rock.b-0.5)*0.065);
	float furnace=0.43*flow.g+0.26*loss.g+0.21*rock.a+0.10*flow.a;
	float fracture=rock.r+0.128*(rock.b-0.5)+0.075*(loss.b-0.5);
	float channel=0.19+0.97*(furnace-0.48)+0.075*loss.a-(1.0-shore_fade)*0.256;
	float width=max(0.016,min(0.18,fwidth(fracture)*0.37));
	float skin=smoothstep(channel-0.065-width,channel+0.071+width,fracture);
	float melt=clamp(0.23+0.85*(furnace-0.48)-0.70*fracture+loss.b*0.28,0.0,1.0);
	float thin=smoothstep(0.92,1.0,1.0-loss.r)*smoothstep(0.19,0.67,flow.a);
	float heat=clamp((1.0-skin)*(0.33+0.99*melt)+thin*0.22+0.09*rock.b,0.0,1.0)*mix(0.35,1.0,shore_fade);
	float rim=(1.0-smoothstep(0.0,0.37,max(0.0,fracture-channel)))*skin;
	float relief=clamp(0.31*rock.b+0.3*loss.b+0.31*rock.g+0.28*fracture,0.0,1.0);
	vec3 plate=mix(vec3(0.035,0.019,0.030),vec3(0.235,0.188,0.176),relief*relief);
	vec3 temper=mix(vec3(0.058,0.006,0.005),vec3(0.98,0.112,0.012),smoothstep(0.07,0.47,heat));
	temper=mix(temper,vec3(1.0,0.53,0.041),smoothstep(0.45,0.81,heat));
	temper=mix(temper,vec3(1.0,0.90,0.42),smoothstep(0.78,1.0,heat));
	ALBEDO=plate*skin*sight;
	EMISSION=(temper+vec3(0.39,0.04,0.014)*rim*(0.25+flow.b)+plate*0.29)*sight;
	ROUGHNESS=0.83-0.31*heat;
	SPECULAR=0.13;
	NORMAL_MAP=vec3(0.5+skin*(rock.b-0.5)*0.53,0.5+skin*(loss.b-0.5)*0.63,1.);
}
