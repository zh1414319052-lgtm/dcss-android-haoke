shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// 墙面纯白色粉笔标记：A 通道为粗糙粉笔笔触颗粒，R 通道为笔画绘制顺序（0.0 -> 1.0）
uniform sampler2D mark_tex : filter_linear_mipmap, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float erase_alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 s = texture(mark_tex, UV);
	float stroke_order = s.r;
	float reveal = 1.0 - smoothstep(progress - 0.04, progress + 0.01, stroke_order);
	float a = s.a * reveal * erase_alpha;
	if (a < 0.04) {
		discard;
	}
	vec3 chalk_col = vec3(1.0, 1.0, 1.0);
	ALBEDO = chalk_col;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	// 微冷纯白漫反射自亮，中和火把暖橘光，在昏暗石墙上呈现真实醒目的白色粉笔印记
	EMISSION = vec3(0.74, 0.78, 0.84);
	ALPHA = a;
}
