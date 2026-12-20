shader_type spatial;
render_mode unshaded, cull_disabled;

// An orthographic studio. Three fixed softboxes and a warm reflected floor.
// Only the optional, transparent equipment viewport uses this material.
uniform sampler2D skin : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 pigment : source_color = vec4(1.0);
uniform float polished = 0.5;
uniform float sheen = 0.;
uniform bool painted = true;

void fragment(){
	vec4 surface=texture(skin,UV)*pigment;
	if(surface.a<0.2) discard;
	vec3 dye=painted ? COLOR.rgb : vec3(1.0);
	// The glTF files supply linear vertex colors, even in Compatibility.
	if(OUTPUT_IS_SRGB) dye=pow(max(dye,vec3(0.0)),vec3(0.47));
	vec3 base=surface.rgb*dye;
	vec3 n=normalize(NORMAL);
	if(n.z<0.) n=-n;
	float edge=pow(max(0.,1.-n.z),2.5);
	float warm=max(0.,dot(n,normalize(vec3(-.57,.72,.55))));
	float cool=max(0.,dot(n,normalize(vec3(.82,.06,.43))));
	float bounce=max(0.,dot(n,normalize(vec3(.2,-.8,.18))));
	vec3 r=reflect(vec3(0.,0.,-1.),n);
	float blade=pow(max(0.,dot(r,normalize(vec3(-.86,.87,.28)))),10.+polished*10.);
	float strip=1.-smoothstep(.03,.13+(.90-polished)*.08,abs(dot(r,normalize(vec3(.95,.2,.09)))-.7));
	float seam=pow(max(0.,dot(r,normalize(vec3(.89,.75,-.1)))),6.);
	vec3 light=vec3(.62,.64,.74)+warm*vec3(.65,.56,.4)+cool*vec3(.3,.36,.43)+bounce*vec3(.23,.11,.06);
	vec3 ray=vec3(.96,.83,.63)*blade+vec3(.72,.87,1.)*(strip*.41+seam*.66);
	vec3 value=base*light+(.09+polished*.62)*ray+edge*vec3(.21,.34,.4)*(.44+.56*polished);
	// A reflection moves as the player rotates inspected metal. No clock:
	// the viewport can still be frozen between gestures.
	if(sheen>0.){
		float line=1.-smoothstep(.018,.13,abs(r.x*.49+r.y*.87+.18));
		float white=smoothstep(.06,.42,min(base.r,base.b));
		float glint=clamp(.16*white+.65*line+.86*edge,.0,1.)*sheen;
		value+=vec3(.18,.95,.88)*glint*(.5+.5*polished);
		value.r*=1.-.28*glint;
	}
	ALBEDO=min(value,vec3(1.));
}
