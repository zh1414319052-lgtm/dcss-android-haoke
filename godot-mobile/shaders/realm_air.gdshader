shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec2 hero=vec2(-100.);
varying vec3 color;
varying float brightness;
void vertex(){
	float n=INSTANCE_CUSTOM.x;
	float time=TIME;
	int z=clamp(int(INSTANCE_CUSTOM.w*10.),0,9);
	vec3 at=MODEL_MATRIX[3].xyz;
	float awaken=1.-smoothstep(.44,3.12,length(hero-at.xz));
	vec2 dir=vec2(sin(n*97.4),cos(n*97.4));
	float seed=INSTANCE_CUSTOM.y;
	float phase=fract(n+time*(.21+seed*.17));
	float age=sin(phase*3.1415926);
	vec2 size=vec2(.081+.036*seed);
	color=COLOR.rgb;
	brightness=.64*age;
	if(z==1){
		// Fireflies spiral up as the explorer brushes the roots.
		float wave=sin(n*19.+.85*time);
		vec2 twist=vec2(cos(time*(.94+seed*.74)+n*31.),sin(time*1.06+seed*11.));
		at.xz+=twist*(.21+.19*seed+.26*awaken)+dir*(.31+.23*seed);
		at.y+=.29+.24*seed+.214*wave+awaken*(.18+.27*seed);
		brightness=(.57+.33*awaken)*(.72+.28*sin(n*21.2+time*4.16));
		size*=1.18;
		color=mix(color,vec3(.97,1.,.134),seed*.85);
	}else if(z==2){
		float rise=fract(time*(.46+.32*seed)+n);
		at.xz+=dir*.389+vec2(sin(2.74*rise+n*9.4),cos(rise*6.+seed*5.))*.129;
		at.y+=rise*(1.23+seed);
		size*=vec2(.58,1.27);
		brightness=sin(rise*3.14)*.83;
	}else if(z==3){
		at.xz+=vec2(cos(time*.52+seed*9.1),sin(time*.69+n*19.))*.49;
		at.y+=.084+.54*phase;
		size*=vec2(1.66,1.21);
		brightness*=.611;
	}else if(z==4){
		at.xz+=dir*(.19+.277*seed);
		at.y+=.021+.132*age;
		size*=vec2(1.81,.62);
		brightness*=.82;
	}else if(z==6){
		// War-Forge rising incandescent anvil sparks.
		float rise6=fract(time*(.56+.38*seed)+n);
		at.xz+=dir*(.26+.34*seed)+vec2(sin(rise6*8.+n*14.),cos(rise6*6.+seed*9.))*.14;
		at.y+=.12+rise6*(1.55+seed*.9);
		size*=vec2(.48,1.38);
		brightness=sin(rise6*3.14159)*.92;
	}else if(z==7){
		// Glacial Cathedral drifting diamond snow-glints.
		float drift7=fract(n-time*(.14+.11*seed));
		at.xz+=dir*(.34+.42*seed)+vec2(cos(time*.7+n*17.),sin(time*.8+seed*13.))*.22;
		at.y+=.18+drift7*1.75;
		size*=vec2(.92,.92);
		brightness=sin(drift7*3.14159)*(.68+.32*sin(time*5.2+n*31.));
	}else if(z==8){
		// Living Slime rising wobbling caustic bubbles.
		float bub=fract(time*(.28+.20*seed)+n);
		at.xz+=dir*(.22+.36*seed)+vec2(sin(bub*7.+seed*11.),cos(bub*5.+n*13.))*.11;
		at.y+=.08+bub*(1.12+seed*.62);
		size*=vec2(1.24,1.24)*(0.7+0.4*sin(bub*3.14159));
		brightness=sin(bub*3.14159)*.78;
	}else if(z==9){
		// Zot Sanctum orbiting cosmic violet-gold star-motes.
		float orbit9=time*(.55+.35*seed)+n*18.8;
		float rad9=.24+.48*seed+.18*awaken;
		at.xz+=vec2(cos(orbit9),sin(orbit9))*rad9;
		at.y+=.22+phase*(1.68+seed*.74);
		size*=mix(1.05,1.55,awaken);
		brightness=(.62+.34*awaken)*age*(.74+.26*sin(time*4.8+n*27.));
		color=mix(color,vec3(.98,.82,.42),step(.55,seed)*.72);
	}else{
		at.xz+=dir*(.112+.611*seed)+.19*vec2(cos(phase*3.1+seed*7.),sin(phase*5.2+n*7.4));
		at.y+=phase*(1.02+seed*.76);
		brightness*=.27+awaken*.62;
		size*=mix(1.,1.63,awaken);
	}
	brightness*=1.-smoothstep(12.,22.,length(at-CAMERA_POSITION_WORLD));
	vec4 view=VIEW_MATRIX*vec4(at,1.);
	view.xy+=VERTEX.xy*size;
	POSITION=PROJECTION_MATRIX*view;
}
void fragment(){
	vec2 q=UV*2.-1.;
	float r=dot(q,q);
	float edge=max(0.,1.-r);
	float dot0=1.-smoothstep(.016,.061,r);
	ALBEDO=mix(color,vec3(1.,.93,.71),.64*dot0);
	ALPHA=brightness*(.26*edge*edge*edge+dot0);
}
