shader_type spatial;
render_mode cull_disabled,unshaded,depth_draw_opaque;
uniform bool wing=false;
varying vec3 paint;
varying float shine;
void vertex(){
	paint=COLOR.rgb;
	if(wing){
		float t=TIME*(13.8+float(INSTANCE_ID%3))+float(INSTANCE_ID)*2.12;
		float flap=.55+.94*sin(t);
		VERTEX.y+=abs(VERTEX.x)*sin(flap);
		VERTEX.x*=cos(flap);
		shine=.38+.25*cos(t);
	}else{
		shine=.58+.29*abs(dot(mat3(MODEL_MATRIX)*NORMAL,vec3(.3,.7,.28)));
	}
}
void fragment(){
	if(wing){
		ALBEDO=paint*vec3(1.,1.,1.11)*(.83+shine*.32);
		ALPHA=.94;
	}else{
		ALBEDO=paint*shine;
		ALPHA=.94;
	}
}
