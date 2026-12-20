shader_type canvas_item;
render_mode unshaded;
void fragment() {
	vec2 p=UV-vec2(.5,.48);
	float radius=dot(p,p);
	float falloff=smoothstep(.062,.515,radius);
	float edge=smoothstep(.285,.54,abs(p.y));
	COLOR=vec4(.014,.020,.043,.294*falloff+.078*edge);
}
