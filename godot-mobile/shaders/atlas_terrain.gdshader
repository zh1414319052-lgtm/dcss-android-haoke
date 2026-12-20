shader_type canvas_item;
render_mode unshaded;
// A single nearest-filtered texel describes each surveyed square. Derive the
// inked outline from its neighbours, so a newly found wall has no stale seams.
uniform float pitch=12.;
varying vec4 tint;
void vertex(){tint=COLOR;}
float kind_at(sampler2D sheet,vec2 uv){
	if (min(uv.x,uv.y)<0. || max(uv.x,uv.y)>=1.) {return 0.;}
	return mod(floor(texture(sheet,uv).a*255.+.5),32.);
}
float near_edge(float coord,float px){return 1.-smoothstep(.63,1.61,coord*px);}
float circle_mask(vec2 p,vec2 center,float radius) {
	return 1.-smoothstep(radius-.03,radius+.015,distance(p,center));
}
vec3 canopy(vec2 p, vec3 low, vec3 high) {
	// Leaves, a tiny cast shadow, and a forked trunk. No triangular glyph
	// here: only stair symbols should look like arrows.
	float leaf=length(p-vec2(.50,.40));
	leaf=min(leaf,length(p-vec2(.31,.51))+.055);
	leaf=min(leaf,length(p-vec2(.69,.53))+.067);
	vec3 moss=vec3(.16,.31,.26);
	moss=mix(moss,vec3(.085,.19,.17),circle_mask(p,vec2(.56,.59),.43));
	if (abs(p.x-.5)<.065 && p.y>.61 && p.y<.91) moss=vec3(.68,.47,.26);
	vec3 leaves=mix(high,low,smoothstep(.14,.72,p.y+.16*(p.x-.5)));
	leaves+=.085*circle_mask(p,vec2(.43,.30),.14);
	return mix(moss,leaves,1.-smoothstep(.29,.33,leaf));
}
void fragment(){
	vec4 ink=texture(TEXTURE,UV);
	vec2 grid=UV/TEXTURE_PIXEL_SIZE;
	vec2 q=fract(grid);
	vec2 d=min(q,1.-q);
	float info=floor(ink.a*255.+.5);
	float k=mod(info,32.);
	float lit=step(32.,info);
	float grain=fract(sin(dot(mod(floor(grid),vec2(13.,17.)),vec2(6.517,7.136)))*127.83);
	float detail=smoothstep(6.,16.,pitch);
	vec3 c=ink.rgb;
	if (info<.5) {
		COLOR=vec4(0.);
	} else if(info>64.) {
		COLOR=ink*tint;
	} else {
		if(k==2.) {
			c*=.72+.18*grain;
			// North/west glints, and a brighter lip where rock meets a passage.
			vec2 spot=(floor(grid)+.5)*TEXTURE_PIXEL_SIZE;
			float edge=0.;
			if(d.x*pitch<1.6){
				float adj=kind_at(TEXTURE,spot+vec2(sign(q.x-.5)*TEXTURE_PIXEL_SIZE.x,0.));
				edge=max(edge,near_edge(d.x,pitch)*(adj==2.?0.:(adj<.5?.37:1.)));
			}
			if(d.y*pitch<1.6){
				float adj=kind_at(TEXTURE,spot+vec2(0.,sign(q.y-.5)*TEXTURE_PIXEL_SIZE.y));
				edge=max(edge,near_edge(d.y,pitch)*(adj==2.?0.:(adj<.5?.37:1.)));
			}
			float seam=detail*near_edge(fract(q.x+q.y)*.55,pitch);
			float brick=detail*near_edge(min(d.y,min(d.x,abs(q.y-.5))),pitch);
			c=mix(c*(1.-.16*seam-.19*brick),vec3(.63,.82,.91),edge*.95);
		} else if(k>=3. && k<=5.) {
			float wave=abs(q.y-.48-.13*sin((q.x+grain)*6.283));
			float crest=(1.-smoothstep(.03,.115,wave))*smoothstep(.04,.32,d.x);
			c=mix(c,(k==5.?vec3(1.,.93,.37):vec3(.7,.95,1.)),crest*(.32+.41*detail));
			c*=.91+grain*.15;
		} else if(k==6. || k==7.) {
			bool horizontal=kind_at(TEXTURE,UV+vec2(TEXTURE_PIXEL_SIZE.x,0.))==2. || kind_at(TEXTURE,UV-vec2(TEXTURE_PIXEL_SIZE.x,0.))==2.;
			vec2 h=horizontal?d:d.yx;
			float bar=step(.21,h.y);
			if(k==7.){bar*=1.-step(.21,h.x);}
			c=mix(vec3(.25,.17,.115),c,bar);
			if(k==7. && h.x>.21){c=vec3(.68,.61,.47);}
		} else if(k==8.) {
			c=canopy(q,vec3(.13,.52,.32),vec3(.58,.91,.55));
		} else {
			// Light along the top masonry joint, shade the side nearest rock.
			float gap=near_edge(min(d.x,d.y),pitch);
			vec2 n=d.x<d.y?vec2(sign(q.x-.5),0.):vec2(0.,sign(q.y-.5));
			float rock=kind_at(TEXTURE,UV+n*TEXTURE_PIXEL_SIZE)==2.?1.:0.;
			float edge=1.-smoothstep(.01,.252,min(d.x,d.y));
			c*=.94+.10*grain-.17*detail*gap-.23*edge*rock;
			c+=vec3(.115,.105,.076)*detail*near_edge(abs(q.y-.058),pitch)*step(.08,q.x)*step(q.x,.92);
		}
		float mem=k==1.?.77:(k==2.?.66:.84);
		vec3 muted=mix(c*mem,vec3(.11,.21,.29),k==1.?.21:.08);
		COLOR=vec4(mix(muted,c,lit),1.)*tint;
	}
}
