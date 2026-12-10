shader_type canvas_item;

// 预览换台用的雪花（老电视没信号那一片噪点）。
//
// 参考「UV 切格子 + 每格三通道随机 + static 混合」的写法：
//   grid_size 决定一格多大（= 整块矩形横向切多少格），static 决定噪点吃掉多少底色，
//   底色来自节点自己的 color，所以想换色调改 ColorRect 的颜色就行，不用重编着色器。
//
// 和参考写法只有一处不同：alpha 不写死成 1.。
// 换台的「盖满 → 散开」靠脚本 tween 节点的 modulate.a，写死 1. 的话淡出会失效。

uniform float static : hint_range(0.0, 1.0) = 0.5;
uniform float grid_size : hint_range(8.0, 400.0, 1.0) = 110.0;

float random(vec2 uv) {
	return fract(sin(dot(uv, vec2(123.323, 2124.4325))) * 86678.23651539);
}

void fragment() {
	// 每帧重掷一次：把时间量化成 24 次/秒的整数帧号，再换成种子加进坐标，
	// 噪点就一格一格地跳，而不是平滑地抖（参考写法里是加 TIME * 0.00001，
	// 但坐标乘出来已经有 1e10 量级，这么小的偏移在 float 里被直接吃掉，噪点会冻住）。
	float frame = floor(TIME * 24.0);
	vec2 seed = vec2(frame * 13.0, frame * 7.0);

	// round 而不是 floor：格子以格心为基准，缩放时不会整体偏半格
	vec2 grid_uv = round(UV * grid_size);
	vec3 noise_color = vec3(
		random(grid_uv + seed),
		random(grid_uv + seed + vec2(1.0)),
		random(grid_uv + seed + vec2(2.0))
	);
	COLOR.rgb = mix(COLOR.rgb, noise_color, static);
}
