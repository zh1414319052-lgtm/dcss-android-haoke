shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D streak_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 core_col : source_color = vec3(1.0, 0.96, 0.84);
uniform vec3 edge_col : source_color = vec3(1.0, 0.44, 0.08);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity = 3.2;

void fragment() {
	// UV.x 沿 3D 弯曲月牙挥砍弧线方向 0 -> 1，UV.y 从刃根(0)到锋刃外沿(1)
	float head = progress * 1.20;
	float tail = head - 0.58;
	float along = smoothstep(tail, head - 0.05, UV.x) * (1.0 - smoothstep(head - 0.03, head + 0.06, UV.x));
	float tip_taper = pow(sin(clamp(UV.x, 0.0, 1.0) * 3.14159265), 0.72);

	// 高对比度拉丝空气撕裂纹理 + 锐利白炽锋刃外沿，彻底消除发白实心块感
	float n1 = texture(streak_tex, vec2(UV.x * 2.6 - progress * 2.1, UV.y * 1.4)).a;
	float n2 = texture(streak_tex, vec2(UV.x * 5.2 - progress * 3.2, UV.y * 0.85 + 0.18)).a;
	float streaks = pow(clamp(n1 * 0.75 + n2 * 0.60, 0.0, 1.0), 1.65);

	float razor_edge = pow(smoothstep(0.70, 0.96, UV.y), 1.5) * (1.0 - smoothstep(0.96, 1.0, UV.y));
	float inner_ribbons = smoothstep(0.14, 0.74, UV.y) * (1.0 - smoothstep(0.86, 1.0, UV.y)) * streaks * 0.62;
	float env = sin(clamp(progress, 0.0, 1.0) * 3.14159265);

	float mask = clamp((inner_ribbons + razor_edge * 1.55) * along * tip_taper * env * 1.5, 0.0, 1.0);
	vec3 col = mix(edge_col, core_col, clamp(razor_edge * 1.35 + streaks * 0.25, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = mask;
}
