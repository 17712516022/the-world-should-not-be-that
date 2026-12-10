shader_type canvas_item;
render_mode blend_add, unshaded;

// 探针闪光：玩家点「显示碰撞」时压在游戏画面上的一层加色叠加。
//
// 只做一件事：点下的瞬间整屏亮一下，几帧之内淡透。
// 真正「亮出碰撞体、再在 2 秒里慢慢消失」的是 CollisionShape 那边
// （EventBus.peek_strength 的包络），这一层只是给按下加个「电源通了」的反馈。
//
// 用 blend_add：黑色不改变画面，只有亮点往上加，不会把关卡糊住。

// 闪光的颜色：偏绿，和碰撞体的填充色同一族
uniform vec4 glow_color : source_color = vec4(0.60, 0.95, 0.68, 1.0);
// 0 = 刚点亮，1 = 完全熄灭
uniform float progress : hint_range(0.0, 1.0) = 1.0;
// 那一下闪的强度
uniform float flash_strength : hint_range(0.0, 3.0) = 0.8;

void fragment() {
	float t = clamp(progress, 0.0, 1.0);

	// 瞬间闪亮：t 一离开 0 就是最亮，pow 收得很快，只剩起手那几帧的亮度
	float blink = pow(max(1.0 - t, 0.0), 10.0) * flash_strength;

	// blend_add：rgb 为 0 的地方等于什么都没加
	COLOR = vec4(glow_color.rgb * blink, 1.0);
}
