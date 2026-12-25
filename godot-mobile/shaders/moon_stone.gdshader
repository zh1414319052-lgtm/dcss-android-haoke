// The masonry is lit by real directional and point lights.
// All UV are world locked: wet patches do not swim as the camera moves.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cavity : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D survey : filter_linear, repeat_disable;
uniform sampler2D region_map : filter_linear, repeat_disable;
varying flat int district;
// A world-space gobo cast by the high, stained skylights.
uniform sampler2D rose : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 foot0=vec4(-300.,-300.,3.,0.);
uniform vec4 foot1=vec4(-300.,-300.,3.,0.);
uniform float glass_energy=1.;
uniform vec2 seal = vec2(-200.0);
uniform vec2 hero = vec2(-200.0);
uniform bool recalled = false;
uniform bool vertical = false;
uniform vec3 pigment : source_color = vec3(1.0);
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp=(MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	vec2 pin=(MODEL_MATRIX[3].xz/1.8+.5)/vec2(textureSize(region_map,0));
	district=clamp(int(floor(textureLod(region_map,pin,0.).a*10.)),0,9);
	// PlaneMesh may have a random 90 degree orientation in the pooled terrain.
	if (!vertical) {
		TANGENT=normalize(transpose(mat3(MODEL_MATRIX))*vec3(1.,0.,0.));
		BINORMAL=normalize(transpose(mat3(MODEL_MATRIX))*vec3(0.,0.,1.));
	}
}

float smooth_hash(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	vec4 n=fract(sin(vec4(dot(i,vec2(41.0,157.0)))+vec4(0.,41.,157.,198.))*2272.93);
	return mix(mix(n.x,n.y,f.x),mix(n.z,n.w,f.x),f.y);
}

vec2 surface_wave(vec4 step0,vec2 v){
	if(step0.z>=1.26) return vec2(0.);
	float t=step0.z;
	float r=length(v-step0.xy);
	float d=r-.05-1.19*t;
	float env=step0.w*(1.-smoothstep(.08,1.21,t))*smoothstep(.025,.145,t);
	return vec2(sin(d*37.)*env*(1.-smoothstep(.006,.285,abs(d))), (1.-smoothstep(.046,.259,abs(d)))*env);
}
void fragment() {
	vec2 u=vertical ? vec2((abs(wn.x)>.5 ? wp.z*sign(wn.x) : -wp.x*sign(wn.z))*.185,-wp.y*.26) : wp.xz*.207;
	if (vertical && abs(wn.y)>.5) { u=wp.xz*.362; }
	vec3 s=texture(stone,u).rgb;
	vec3 pores=texture(grain,wp.xz*.137+wp.y*.09).rgb;
	vec3 orm=texture(cavity,u).rgb;
	vec2 atlas=(wp.xz/1.8+.5)/vec2(textureSize(survey,0));
	vec4 explored=texture(survey,atlas);
	vec2 region=explored.rg;
	float noise=smooth_hash(wp.xz*.62+wp.y*.45);
	float fleck=clamp(pores.g*1.75,0.,1.);
	float edge=vertical ? clamp(wp.y*1.92+.27,0.0,1.0) : smoothstep(.43,.98,region.r);
	float wet=smoothstep(.39,.72,noise*.69+fleck*.31)*smoothstep(.30,.92,orm.r);
	float occlusion=clamp(orm.r*orm.r*.78+.22,.20,1.);
	vec3 tint=vertical?vec3(.938,.914,.957):vec3(1.076,.993,1.014);
	tint*=mix(vec3(.773,.81,.84),vec3(1.04,1.017,.985),smoothstep(.19,.78,noise));
	vec3 base=s*tint*pigment*mix(.82,1.20,fleck);
	base*=mix(.43,1.,edge)*mix(.41,1.,occlusion);
	if (vertical) {base*=.835+.176*smoothstep(.57,1.64,wp.y);}
	vec3 mineral=texture(region_map,atlas).rgb*2.;
	base*=mineral;
	float contact=0.;
	if (!vertical) {
		// Near a foundation the pavement gets less skylight. Survey neighbours
		// are sampled from the discovered map, never hidden map information.
		vec2 cell=vec2(.92)/vec2(textureSize(survey,0));
		float walk=texture(survey,atlas+vec2(cell.x,0.)).r+texture(survey,atlas-vec2(cell.x,0.)).r;
		walk+=texture(survey,atlas+vec2(0.,cell.y)).r+texture(survey,atlas-vec2(0.,cell.y)).r;
		contact=1.-smoothstep(2.16,4.,walk);
		float lichen=smoothstep(.39,.80, (1.-edge)*.65+fleck*.53+noise*.27-.28);
		base=mix(base,vec3(.15,.235,.145)*(.6+fleck),lichen*.77);
		// Rain-dark slabs and a restrained, chiseled register around the arrival seal.
		base*=1.-.078*wet;
		// Scattered, warmer sky bounce in the pores. Preserve deep cracks.
		base+=vec3(.052,.028,.023)*smoothstep(.24,.86,orm.r);
		base*=mix(vec3(1.),vec3(.56,.65,.775),contact);
		vec2 q=wp.xz-seal;
		float r=length(q);
		if(r<3.64) {
			float a=atan(q.y,q.x);
			float spill=1.-smoothstep(.5,1.6,r);
			float edge_light=smoothstep(1.85,2.11,r)*(1.-smoothstep(2.18,2.56,r));
			float beam=smoothstep(.61,.997,cos((a-.065)*8.))*smoothstep(1.95,3.04,r)*(1.-smoothstep(3.1,3.54,r));
			base*=mix(vec3(1.),vec3(.79,.83,.86),1.-smoothstep(2.39,2.63,r));
			base*=1.-.27*edge_light;
			EMISSION=vec3(.083,.45,.62)*(spill*.42+.16*beam+edge_light*.069)*(.84+.16*sin(TIME*1.2+r*4.))*region.g;
		}
	}
	float shafts=smoothstep(.28,.72,smooth_hash(wp.xz*vec2(.35,.23)+vec2(wp.y*.2,wp.x*.29)));
	base*=.87+.209*shafts;
	if (!vertical && !recalled) {
		float span=length(wp.xz-seal);
		float lightwell=(.05+.694*smoothstep(1.91,3.49,span))*(1.-smoothstep(4.13,6.32,span));
		float bloom=1.-smoothstep(.12,.57,base.g);
		// The rosette admits light from one high side of the arch. Let its
		// penumbra reach the bronze rim instead of washing the entire floor.
		vec2 ray=wp.xz-seal;
		float opening=smoothstep(-.36,.66,dot(ray,vec2(.159,.987))/max(.18,span));
		float scatter=lightwell*bloom*occlusion*edge*mix(.48,1.09,opening);
		// Broaden only the exposed patch around the rosette, retaining the
		// slab normals and the contact occlusion where the jamb meets the floor.
		base+=vec3(.183,.213,.248)*scatter;
		base*=1.-.139*lightwell*(1.-opening)*(1.-contact);
	}
	if(recalled) {
		base*=mix(vec3(.19,.29,.41),vec3(.51,.64,.72),smoothstep(.01,.47,region.g));
	}
	float boot=1.-smoothstep(.12,.73,length((wp.xz-hero)*vec2(1.,1.23)));
	if(!vertical){base*=1.-.61*boot;}
	// Diffuse the pin-sharp highlights from the far side of wet paving.
	float depth=length(wp-CAMERA_POSITION_WORLD);
	float distant=smoothstep(8.4,12.65,depth)*(1.-smoothstep(.837,.98,abs(INV_VIEW_MATRIX[2].y)));
	if(!vertical) {
		base*=1.-distant*.113;
		// Preserve the cold worn edges of the radial paving, avoid flat gray
		// patches where the moonlight and nearby lantern pools overlap.
		float sky=smoothstep(2.35,5.28,length(wp.xz-seal));
		base*=mix(vec3(.96,.962,.984),vec3(.794,.899,.984),sky*mix(.24,1.,contact));
		base+=vec3(.003,.004,.005)*(1.-contact)*smoothstep(.38,.84,orm.r);
	}
	// Window light bends over the bevels of damp ashlar. The projection is
	// fixed to the masonry in world space, including through camera changes.
	vec2 ripple=vec2(0.);
	if(!recalled) {
		if(!vertical) ripple=surface_wave(foot0,wp.xz)+surface_wave(foot1,wp.xz);
		vec2 origin=(seal.x>0.?seal:vec2(0.))+vec2(-2.44,4.37);
		vec2 q=wp.xz-origin;
		q+=vec2(1.24,-.69)*wp.y;
		vec2 axis=vec2(dot(q,vec2(.858,-.514)),dot(q,vec2(.514,.858)));
		vec2 center=mod(axis+vec2(8.5,6.1),vec2(17.,12.2))-vec2(8.5,6.1);
		vec2 iris=center*vec2(.0732,.124);
		vec2 rays=iris+.5+(pores.rg-.26)*.027+sin(wp.xz*2.+TIME*.61)*.0017;
		vec3 glass=texture(rose,clamp(rays,vec2(.001),vec2(.999))).rgb;
		float clear=1.-smoothstep(.39,.51,length(iris));
		float blink=.931+.069*sin(TIME*.73+wp.z*1.34+wp.x*.8);
		float strength=clear*blink*region.g*(.28+.72*edge)*occlusion*(vertical?.38:1.);
		strength*=mix(.13,1.,smoothstep(2.17,3.52,length(wp.xz-seal)));
		strength*=glass_energy*(1.-boot*.63);
		if(district!=0) strength*=district==5?.57:(district==9?.18:(district==7?.22:(district==8?.20:.303)));
		// Keep the lead work readable even on damp, brightly polished slabs.
		float luster=dot(glass,vec3(.252,.64,.108));
		vec3 pane=mix(glass,vec3(luster),.126);
		float texture_gain=.804+.112*fleck+.034*wet;
		// Coloured caustics belong on the flagstones, behind the traveller.
		// Absorb them in the mortar, under the boot and outside the entry bay.
		if(!vertical && district==0 && seal.x>0.) {
			vec2 floor_ray=wp.xz-seal;
			float fan=smoothstep(1.44,3.08,floor_ray.y+.27*floor_ray.x);
			float bay=1.-smoothstep(5.13,7.12,length(floor_ray));
			texture_gain*=1.+(1.66-.89*smoothstep(.34,.845,luster))*fan*bay*(.45+.55*occlusion);
		}
		EMISSION+=pane*vec3(.378,.365,.463)*strength*texture_gain;
		EMISSION+=vec3(.074,.082,.086)*clear*strength*(1.-smoothstep(.1,.38,base.g));
		if(!vertical && seal.x>0.) {
			// Grazing skylight scatters off the worn lip surrounding the disk.
			vec2 d=wp.xz-seal;
			float rim=smoothstep(1.96,2.84,length(d))*(1.-smoothstep(3.19,4.54,length(d)));
			float gleam=.112+.888*max(0.,dot(normalize(d+vec2(.01)),vec2(.158,.987)));
			float quiet=1.-smoothstep(.084,.43,luster);
			float sheen=.47+.39*wet+.42*fleck;
			EMISSION+=vec3(.237,.278,.304)*rim*gleam*quiet*sheen*edge*occlusion;
		}
		base+=pane*.115*strength;
		if(!vertical) {
			// Ripples, reflected torch flame and cool, wind-raked veining.
			float ripple_mask=(.32+.68*wet)*(.47+.53*edge);
			EMISSION+=vec3(.133,.383,.535)*max(.0,ripple.x)*ripple_mask;
			base*=1.-ripple.x*.263*ripple_mask;
			vec3 world_eye=normalize(CAMERA_POSITION_WORLD-wp);
			vec2 echo=reflect(-world_eye,vec3(0.,1.,0.)).xz;
			float graze=pow(1.-abs(world_eye.y),1.73);
			float wash=wet*graze*(.54+.46*fleck)*region.g;
			float ribbon=smoothstep(.57,.98,cos(dot(wp.xz+echo*.55,vec2(.76,-1.52))+pores.r*2.1+sin(TIME*.81+wp.x)*.166));
			EMISSION+=vec3(.122,.359,.53)*wash*(.28+.94*ribbon);
		}
	}
	// No hazardous floor markings. Paving changes wear, moisture, veins and
	// reflected colour. All patterns are continuous in world space.
	float bounce=region.g*edge*occlusion*(1.-boot*.67);
	if(district==1){
		float moss=smoothstep(.27,.74,noise*.44+fleck*.43+contact*.18-.056*wp.y);
		base=mix(base,vec3(.114,.227,.096)*(.24+pores*.83+fleck*.77)*occlusion,moss*.81);
		vec2 leaves=wp.xz*vec2(2.63,2.12)+vec2(.22,-.26)*wp.y;
		float sun=sin(leaves.x+sin(leaves.y+TIME*.34))+.7*sin(leaves.y*1.44+cos(leaves.x*1.69+TIME*.52));
		float lace=smoothstep(-.07,1.368,sun+fleck*.48);
		base*=.846+.37*lace;
		EMISSION+=vec3(.157,.218,.071)*bounce*lace*(.09+.65*wet)*(.49+.51*noise);
		wet*=.71;
	} else if(district==2){
		base*=vec3(.825,.9,.946);
		float bank=(vertical?1.-smoothstep(.1,1.67,wp.y):contact);
		float heat=sin(2.87*TIME+wp.z*1.14+wp.x*.69);
		EMISSION+=vec3(.128,.045,.016)*bounce*bank*bank*(.67+.141*heat);
		wet*=.43;
	} else if(district==3){
		float low=vertical?1.-smoothstep(.05,.86,wp.y):contact;
		float drift=.56+.38*sin(dot(wp.xz,vec2(2.27,.91))+2.4*noise-TIME*.71);
		base*=.893+.11*noise;
		EMISSION+=vec3(.088,.158,.29)*bounce*drift*low;
		wet*=.82;
	} else if(district==4){
		vec2 a=wp.xz*2.137+wp.y*1.37+vec2(1.61,-1.33)*ripple.x;
		vec2 b=sin(a.yx*1.382+vec2(.81,-.76)*TIME);
		vec2 c=sin(a+.88*b+vec2(.31,.421)*TIME);
		float caustic=abs(c.x+c.y*.81+sin((a.x+a.y)*.82+TIME*.77)*.28);
		float crest=1.-smoothstep(.01,.20,caustic);
		float spread=(vertical?1.-smoothstep(.48,1.92,wp.y):1.)*(.54+.46*noise);
		EMISSION+=vec3(.065,.279,.336)*bounce*(.136+crest*.55)*spread;
		base*=.93+.19*spread;
		wet=max(wet,.46+.376*noise);
	} else if(district==5){
		float warm=vertical?.13:contact;
		base*=.814;
		EMISSION+=vec3(.162,.108,.057)*bounce*warm*(.38+.51*wet);
		if(!vertical && length(wp.xz-seal)>4.12){
			vec2 a=abs(fract(wp.xz/3.6+.25)-.5)*3.6;
			float line=1.-smoothstep(.018,.049,abs(a.x+a.y-1.793));
			float tile=1.-smoothstep(1.71,1.80,a.x+a.y);
			base*=.81+.19*tile;
			base=mix(base,vec3(.531,.348,.137)*occlusion,line*.51);
			EMISSION+=vec3(.143,.082,.012)*bounce*line*.58;
		}
	} else if(district==6){
		// War-Forge ironstone with subtle warm hearth cracks strictly in mortar seams.
		base*=vec3(.88,.84,.82);
		float seam=vertical?(1.-smoothstep(.08,1.35,wp.y)):contact;
		float crack=(1.-smoothstep(.16,.38,orm.r))*seam;
		float pulse6=.72+.28*sin(TIME*2.3+wp.x*1.4-wp.z*1.1);
		EMISSION+=vec3(.24,.078,.014)*bounce*(seam*.20+crack*.82)*pulse6;
		wet*=.36;
	} else if(district==7){
		// Glacial Cathedral deep blue-slate ice paving with restrained frost mortar veins.
		float rime=smoothstep(.30,.80,noise*.55+fleck*.45+(vertical?.10:contact*.22));
		base=mix(base*vec3(.74,.86,.96),vec3(.24,.40,.56)*(.50+fleck*.45)*occlusion,rime*.42);
		float vein=(1.-smoothstep(.14,.34,orm.r))*(.45+.55*smoothstep(.3,.8,sin(wp.x*3.2+wp.z*2.7+noise*3.)));
		EMISSION+=vec3(.042,.11,.18)*bounce*(vein*.42+contact*.12);
		wet=max(wet,.54+.24*noise);
	} else if(district==8){
		// Living Slime dark wet emerald-chitin floor with subtle caustic crevices.
		float slick=smoothstep(.24,.78,noise*.50+fleck*.50);
		base=mix(base*vec3(.72,.84,.72),vec3(.11,.24,.14)*(.46+pores*.65+fleck*.45)*occlusion,slick*.56);
		vec2 sa=wp.xz*1.95+vec2(TIME*.38,-TIME*.29);
		float acid_vein=(1.-smoothstep(.16,.38,orm.r))*(.55+.45*sin(sa.x+sin(sa.y*1.4+TIME*.8)));
		float base_ooze=vertical?(1.-smoothstep(.08,1.10,wp.y)):contact;
		EMISSION+=vec3(.058,.17,.032)*bounce*(acid_vein*.46+base_ooze*.18);
		wet=max(wet,.64+.18*noise);
	} else if(district==9){
		// Zot Sanctum dark polished obsidian flagstones with crisp electrum-amethyst inlays.
		base*=vec3(.82,.81,.90);
		float edge_glow=vertical?(1.-smoothstep(.10,1.20,wp.y))*.14:contact*.20;
		EMISSION+=vec3(.058,.044,.095)*bounce*edge_glow*(.82+.18*sin(TIME*1.4+wp.x*.9+wp.z*.9));
		if(!vertical){
			vec2 zg=abs(fract(wp.xz/3.6+.25)-.5)*3.6;
			float oct_line=1.-smoothstep(.014,.038,abs(zg.x+zg.y-1.78));
			float sq_line=1.-smoothstep(.012,.034,min(abs(zg.x-1.76),abs(zg.y-1.76)));
			float star_grid=max(oct_line,sq_line*.70);
			float shimmer=.80+.20*sin(TIME*1.85+wp.x*1.1-wp.z*1.3);
			base=mix(base,vec3(.48,.38,.20)*occlusion,oct_line*.46);
			EMISSION+=mix(vec3(.09,.065,.022),vec3(.08,.055,.13),sq_line)*bounce*star_grid*.24*shimmer;
		}
		wet=max(wet,.26+.18*noise);
	}
	// At low oblique zoom, damp paving fills most of the frame. Keep it
	// below the travelling light and the actor's highlights. FP has its
	// own view-dependent response and is excluded below eye height.
	float magnified=(1.-smoothstep(4.70,6.166,CAMERA_POSITION_WORLD.y))*smoothstep(2.33,3.45,CAMERA_POSITION_WORLD.y);
	float glare=magnified*(vertical?.112:.258);
	float range_shade=smoothstep(8.45,12.6,length(wp-CAMERA_POSITION_WORLD))*smoothstep(3.4,5.7,CAMERA_POSITION_WORLD.y);
	if (!recalled) {
		float heat=smoothstep(0.,.58,1.-explored.a);
		float rise=vertical?1.-smoothstep(.1,1.68,wp.y):1.;
		EMISSION+=vec3(.32,.084,.015)*heat*rise*occlusion*(.65+fleck*.54);
	}
	ALBEDO=base*(1.-glare)*(1.-range_shade*.235);
	ROUGHNESS=recalled?.95:clamp(.32+orm.g*.47-(vertical?.13:.262)*wet,.23,.94);
	METALLIC=0.025;
	SPECULAR=vertical?.218:(.112+wet*.067)*(1.-.79*boot)*(1.-.71*distant)*(1.-.45*contact);
	SPECULAR*=1.-magnified*.47;
	NORMAL_MAP=texture(relief,u).rgb;
	NORMAL_MAP.xy+=vec2(.15,-.185)*ripple.x;
	NORMAL_MAP_DEPTH=vertical?1.46:1.26-wet*.22;
	AO=occlusion;
	AO_LIGHT_AFFECT=.46;
}

