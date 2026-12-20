shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// 实时贴合 3D 战斧钢刃采样的动态丝带刀光着色器
// UV.x: 0.0(最旧尾端) -> 1.0(当前实时斧刃)；UV.y: 0.0(近柄内缘) -> 1.0(最外锋刃)；COLOR.a: 随顿帧冻结的寿命淡出
uniform sampler2D streak_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 core_col : source_color = vec3(1.0, 0.97, 0.88);
uniform vec3 edge_col : source_color = vec3(1.0, 0.46, 0.08);
uniform float intensity = 3.0;
uniform float scroll_t = 0.0;

void fragment() {
	float tail_fade = pow(smoothstep(0.0, 0.62, UV.x), 1.25);
	float tip_fade = 1.0 - smoothstep(0.985, 1.0, UV.x);
	float along = tail_fade * tip_fade;

	float n1 = texture(streak_tex, vec2(UV.x * 2.6 - scroll_t * 2.4, UV.y * 1.4)).a;
	float n2 = texture(streak_tex, vec2(UV.x * 5.4 - scroll_t * 3.6, UV.y * 0.85 + 0.17)).a;
	float streaks = pow(clamp(n1 * 0.72 + n2 * 0.62, 0.0, 1.0), 1.55);

	// 极细白炽外刃线紧贴钢刃（UV.y 0.84..0.97），内侧呈炽热琥珀橙拉丝风压拖尾，告别厚白块感
	float razor = pow(smoothstep(0.84, 0.96, UV.y), 1.45) * (1.0 - smoothstep(0.975, 1.0, UV.y));
	float body = smoothstep(0.08, 0.82, UV.y) * (1.0 - smoothstep(0.92, 1.0, UV.y)) * (0.22 + streaks * 0.78);
	float mask = clamp((body * 0.68 + razor * 1.55) * along * COLOR.a * 1.25, 0.0, 0.92);
	vec3 col = mix(edge_col, core_col, clamp(razor * 1.35 + streaks * 0.18, 0.0, 1.0));
	ALBEDO = col * intensity;
	ALPHA = mask;
}
