shader_type canvas_item;

// 编译时的扫描线：一条从头往下走的亮带，身后留一层很淡的余辉。
// 用法：把 ColorRect 铺在代码区上，tween 这个 progress 从 0 到 1。
// 扫描结束后把 intensity 拉到 0，余辉一起淡掉。

uniform vec4 sweep_color : source_color = vec4(0.922, 0.929, 0.914, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
// 亮带的半宽（UV 单位，1.0 = 整个代码区高度）
uniform float head_width : hint_range(0.005, 0.3) = 0.055;
// 身后的余辉长度（UV 单位），太长会糊住代码
uniform float trail : hint_range(0.0, 1.0) = 0.4;
// 余辉里的细横纹密度，像老式扫描显像管
uniform float scanlines = 220.0;

void fragment() {
	float y = UV.y;

	// 扫过的区域 + 越靠近前沿越亮的余辉
	float behind = step(y, progress);
	float fade = clamp(1.0 - (progress - y) / max(trail, 0.0001), 0.0, 1.0);
	float lines = 0.55 + 0.45 * step(0.5, fract(UV.y * scanlines));
	float afterglow = behind * fade * lines;

	// 亮带本身：一条软边，中间再压一条硬亮线
	float head = 1.0 - smoothstep(0.0, head_width, abs(y - progress));
	float core = 1.0 - smoothstep(0.0, 0.0025, abs(y - progress));

	float alpha = (head * 0.55 + afterglow * 0.16 + core * 0.45) * intensity;
	COLOR = vec4(sweep_color.rgb, clamp(alpha, 0.0, 1.0) * sweep_color.a);
}
