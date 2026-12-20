shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
// Each orbital is a star and a train of small fading sparks. All share one draw.
// World-space paths sit inside the surveyed circle, with a narrow variant for alcoves.
uniform float span=1.0;
uniform float awaken=0.;
varying vec3 spectrum;
void vertex() {
	float part=float(INSTANCE_ID);
	float lane=floor(part/14.);
	float rank=mod(part,14.);
	float bright=1.-rank/14.;
	float solar=mod(lane,2.);
	float season=TIME*(.44+.05*mod(lane,4.))*(1.-2.*solar);
	float phase=season+lane*2.431+rank*.039*(2.*solar-1.);
	float radius=(.76+.27*sin(lane*5.43)+.24*cos(lane*7.1+TIME*.25)+.47*awaken)*span;
	float h=.23+(.84+.49*awaken)*(.5+.5*cos(phase*2.+lane))+.12*sin(phase+lane);
	vec3 origin=MODEL_MATRIX[3].xyz+vec3(cos(phase)*radius,h*span,sin(phase)*radius);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],vec4(origin,1.));
	float star=1.-step(.5,rank);
	VERTEX.xy*=(.065+.013*sin(TIME*2.+lane*1.7)+.337*star)*(.4+.6*bright);
	vec3 hue=mix(vec3(.23,.895,1.),vec3(1.,.654,.178),solar);
	spectrum=hue*(.78+.2*sin(phase*3.+lane*3.1))*(.32+.85*star)*bright*bright*(.44+.535*awaken);
}
void fragment() {
	vec2 v=abs(UV*2.-1.);
	float shape=max(0.,1.-length(v));
	float glint=1.-smoothstep(.0,.138,v.x*v.y*6.+v.x*v.x*.33+v.y*v.y*.135);
	float a=shape*shape*(.58+shape*.69)+glint;
	ALBEDO=spectrum*a;
	ALPHA=.999;
}

