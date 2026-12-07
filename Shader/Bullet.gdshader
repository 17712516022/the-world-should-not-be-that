shader_type canvas_item;
render_mode blend_mix;

// 能量子弹：沿本地 +X 方向飞，弹头在前，尾焰往 -X 收细。
// 形状全部按 UV 算，方形贴图只当画布用（项目里挂的是 icon.svg），
// 换任意一张方图效果一样，不用另画素材。

// 白热芯 / 弹身 / 尾焰 / 外圈辉光
uniform vec4 core_color : source_color = vec4(1.0, 0.976471, 0.878431, 1.0);
uniform vec4 body_color : source_color = vec4(1.0, 0.65098, 0.176471, 1.0);
uniform vec4 trail_color : source_color = vec4(0.901961, 0.243137, 0.266667, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.376471, 0.117647, 1.0);

// 弹头尖端所在的 UV x；尾焰从 tail_x 往 0 收
uniform float head_x : hint_range(0.4, 1.0) = 0.74;
uniform float tail_x : hint_range(0.05, 0.6) = 0.30;
// 弹身半高（UV），弹头的圆角半径也是它
uniform float body_half_height : hint_range(0.02, 0.3) = 0.10;
// 外圈辉光的扩散半径 / 强度
uniform float glow_radius : hint_range(0.01, 0.5) = 0.14;
uniform float glow_strength : hint_range(0.0, 2.0) = 0.55;
// 整体脉动速度，以及辉光随机明灭的幅度
uniform float pulse_speed : hint_range(0.0, 60.0) = 16.0;
uniform float flicker : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 uv = UV;
	float y = uv.y - 0.5;
	// 半个像素左右的软边，放大后不会糊成一团
	float edge = 0.012;
	float pulse = sin(TIME * pulse_speed) * 0.5 + 0.5;

	// 弹身：tail_x → head_x 的锥形胶囊，tip 用圆头收口
	float t = clamp((uv.x - tail_x) / max(head_x - tail_x, 0.0001), 0.0, 1.0);
	float half_h = body_half_height * sqrt(t) * (0.94 + 0.06 * pulse);
	float d_body = abs(y) - half_h;
	float d_nose = length(vec2(max(uv.x - head_x, 0.0), y)) - body_half_height;
	float d_tail = tail_x - uv.x;
	float d = max(max(d_body, d_nose), d_tail);
	float body = 1.0 - smoothstep(-edge, edge, d);

	// 白热芯：同一条胶囊缩细，只保留靠前的一段
	float core_head = mix(tail_x, head_x, 0.86);
	float core_tail = mix(tail_x, head_x, 0.36);
	float core_half = body_half_height * 0.42 * sqrt(clamp((uv.x - core_tail) / max(core_head - core_tail, 0.0001), 0.0, 1.0));
	float d_core = max(
		max(abs(y) - core_half, core_tail - uv.x),
		length(vec2(max(uv.x - core_head, 0.0), y)) - body_half_height * 0.42
	);
	float core = 1.0 - smoothstep(-edge, edge, d_core);

	// 尾焰：越往左越细越淡，叠一点波动让它像在烧
	float trail_t = clamp(uv.x / tail_x, 0.0, 1.0);
	float wave = sin(TIME * pulse_speed * 1.7 + uv.x * 42.0) * body_half_height * 0.35 * (1.0 - trail_t);
	float trail_half = body_half_height * 0.55 * trail_t;
	float trail = (1.0 - smoothstep(-edge, edge, abs(y - wave) - trail_half)) * trail_t * trail_t;

	// 外圈辉光：形状外按距离衰减，整体再做一点明灭
	float glow = exp(-max(d, 0.0) / glow_radius) * glow_strength;
	glow *= 1.0 - flicker * 0.35 * (0.5 + 0.5 * sin(TIME * pulse_speed * 3.1 + uv.x * 17.0));

	float alpha = max(max(body, trail * 0.8), glow * 0.35);
	vec3 rgb = mix(trail_color.rgb, body_color.rgb, clamp(t / 0.6, 0.0, 1.0));
	rgb = mix(rgb, core_color.rgb, core);
	rgb += glow_color.rgb * glow * 0.35;

	COLOR = vec4(rgb, clamp(alpha, 0.0, 1.0));
}
