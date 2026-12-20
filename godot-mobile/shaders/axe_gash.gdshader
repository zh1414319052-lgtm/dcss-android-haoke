shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// 墙面真实战斧劈砍永久刻痕着色器：
// R = 笔画顺序 [0..1]（斧刃劈过瞬间按序划开）
// G = 凹槽深度 [0..1]（中间深黑裂隙，边缘逐渐过渡）
// B = 边缘新鲜石茬/崩口粉白 [0..1]（铁斧崩裂石砖/岩石/木壁后露出的浅色切口）
// A = 总体不透明度 [0..1]
uniform sampler2D gash_tex : filter_linear_mipmap, repeat_disable;
uniform vec2 texel_size = vec2(0.0078125, 0.0078125);
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform vec3 chip_tint : source_color = vec3(0.62, 0.59, 0.54);
uniform vec3 groove_tint : source_color = vec3(0.03, 0.025, 0.025);

void fragment() {
	vec4 s = texture(gash_tex, UV);
	float stroke_order = s.r;
	float reveal = 1.0 - smoothstep(progress - 0.03, progress + 0.01, stroke_order);
	float a = s.a * reveal;
	if (a < 0.05) {
		discard;
	}
	float depth = s.g;
	float chip = s.b;

	// 由凹槽深度与崩口高度现场差分合成真实法线凹凸，火把摇曳时裂口边缘会有真实明暗受光！
	float h_l = texture(gash_tex, UV - vec2(texel_size.x, 0.0)).b * 0.45 - texture(gash_tex, UV - vec2(texel_size.x, 0.0)).g;
	float h_r = texture(gash_tex, UV + vec2(texel_size.x, 0.0)).b * 0.45 - texture(gash_tex, UV + vec2(texel_size.x, 0.0)).g;
	float h_d = texture(gash_tex, UV - vec2(0.0, texel_size.y)).b * 0.45 - texture(gash_tex, UV - vec2(0.0, texel_size.y)).g;
	float h_u = texture(gash_tex, UV + vec2(0.0, texel_size.y)).b * 0.45 - texture(gash_tex, UV + vec2(0.0, texel_size.y)).g;
	vec3 n_ts = normalize(vec3((h_l - h_r) * 3.8, (h_d - h_u) * 3.8, 1.0));
	NORMAL_MAP = n_ts * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.65;

	// 中央深邃暗黑裂缝 + 外缘崩裂浅色新鲜石茬（真实斧痕，绝非纯白油漆）
	vec3 col = mix(chip_tint, groove_tint, smoothstep(0.08, 0.68, depth));
	col = mix(col, chip_tint * 1.38, smoothstep(0.28, 0.86, chip) * (1.0 - depth * 0.62));
	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.99, depth);
	METALLIC = 0.02;
	// 极克制微弱环境反射保底，保证昏暗火光边缘仍能一眼辨认深缝与新鲜石茬（绝不发假白光）
	EMISSION = chip_tint * chip * (1.0 - depth) * 0.28;
	ALPHA = clamp(a, 0.0, 0.98);
}
