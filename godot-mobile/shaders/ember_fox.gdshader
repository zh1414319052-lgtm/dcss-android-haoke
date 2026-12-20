shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float phase=0.0;
uniform float motion=1.0;
varying vec3 coat;
varying float strength;
varying float tongue;
varying float streak;

// UV.x measures compliance along the plume, UV.y is the leg falloff.
void vertex(){
	float t=TIME*5.9+phase;
	float u=UV.x;
	float flick=t-u*4.7+VERTEX.x*4.2;
	float paw=UV.y;
	float side=sign(VERTEX.x);
	VERTEX.x+=u*motion*(0.095*sin(flick)+0.036*sin(flick*2.1));
	VERTEX.y+=u*motion*(0.093*cos(flick*1.64)+0.032*sin(flick*2.7));
	VERTEX.z-=u*motion*(0.044+0.048*sin(flick*1.16));
	VERTEX.y+=motion*paw*0.083*sin(t+side*1.53+VERTEX.z*2.4);
	VERTEX.z+=motion*paw*0.074*cos(t+side*1.53);
	float z=VERTEX.z;
	tongue=u;
	streak=0.5+0.5*cos(16.*z+10.*VERTEX.y+VERTEX.x*8.+t*1.99*motion);
	coat=COLOR.rgb;
	strength=sin(t*.8-3.*u)*motion*.062;
}

void fragment(){
	vec3 dye=coat;
	if(OUTPUT_IS_SRGB){dye=pow(max(coat,vec3(0.)),vec3(.45));}
	vec3 n=normalize(NORMAL);
	float upright=clamp(n.y*.53+n.z*.47,0.,1.);
	float rim=pow(1.-max(n.z,0.),2.32);
	float pale=smoothstep(.22,.73,dye.b);
	float fire=smoothstep(.46,.88,dye.r);
	float flame=fire*mix(.09,.54,smoothstep(.025,.55,tongue));
	vec3 sun=vec3(1.,.398,.045);
	vec3 hot=vec3(1.,.775,.18);
	vec3 fur=dye*(.793+.242*upright+strength);
	fur+=sun*(rim*fire*.33+flame*(.36+streak*.7));
	fur+=hot*(.116+pale*.14)*fire;
	fur+=vec3(.016,.012,.023);
	ALBEDO=fur;
}
