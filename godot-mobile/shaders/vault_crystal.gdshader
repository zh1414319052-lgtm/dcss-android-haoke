// A crystal wall is solid and opaque in the dungeon (FFT_OPAQUE).
// Keep its floor contact and edge readable even when the foreground is cut.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D survey: filter_linear, repeat_disable;
uniform sampler2D mineral: filter_linear_mipmap, repeat_enable;
uniform sampler2D detail: hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
varying vec2 square;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	square=MODEL_MATRIX[3].xz/1.8;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	float memory=texture(survey,(square+.5)/vec2(textureSize(survey,0))).g;
	if(memory<.01)discard;
	float top=step(.59,abs(wn.y));
	vec2 fac=abs(wn.x)>.5 ? vec2(wp.z,wp.y) : vec2(wp.x,wp.y);
	vec2 p=mix(fac,wp.xz,top);
	// Turbid mineral layers, defined in world space across adjoining stones.
	// Distort the bedding with existing moss and limestone textures instead
	// of a repeating grid of flat coloured facets.
	vec3 broad=texture(mineral,p*.123+vec2(.211,.382)).rgb;
	vec2 facet=vec2(p.x*.855+p.y*.39,-p.x*.345+p.y*.835);
	facet+=vec2(broad.r-broad.g,broad.g-broad.b)*.75;
	vec3 fleck=texture(mineral,facet*vec2(.347,1.332)).rgb;
	vec3 grain=texture(detail,facet*vec2(.118,.32)).rgb;
	float strata=facet.y*2.61+facet.x*.31+1.91*broad.g+.69*fleck.r+.183*grain.r;
	float fault=abs(fract(strata)-.5);
	float line=1.-smoothstep(.004,.017+min(.087,fwidth(strata)),fault);
	float seam=line*smoothstep(.24,.53,grain.r*.47+fleck.g*.43);
	float veins=abs(fract(strata*.394+fleck.g*.25)-.5);
	float shine=1.-smoothstep(.0,.05,veins);
	float tilt=clamp((grain.g-.39)*4.2,.0,1.);
	float light=clamp(.38*tilt+.32*broad.g+.39*fleck.g+.15*shine,0.,1.);
	vec3 jade=mix(vec3(.026,.078,.133),vec3(.086,.391,.32),light*light);
	jade*=.72+.44*smoothstep(.0,.28,fault);
	jade+=vec3(.087,.188,.163)*shine+vec3(.181,.217,.125)*seam;
	jade*=mix(.42,1.,smoothstep(.0,.8,wp.y))*(1.-.21*top);
	float vis=smoothstep(.05,.81,memory);
	ALBEDO=jade*(.41+.59*vis);
	METALLIC=.22;
	SPECULAR=.255;
	ROUGHNESS=.33+.28*tilt;
	NORMAL_MAP=texture(detail,facet*vec2(.297,.517)).rgb;
	NORMAL_MAP_DEPTH=.49;
	EMISSION=(vec3(.013,.073,.062)*light+vec3(.147,.235,.187)*seam+vec3(.027,.088,.073)*shine)*vis*(1.-.46*top);
}
