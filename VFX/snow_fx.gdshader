shader_type canvas_item;

// 预览换台用的雪花（老电视没信号那一片噪点）。
//
// 用法：铺在预览画面之上的一层 ColorRect，换关卡的那一帧把 modulate.a 拉满，
// 再从 1 淡到 0 —— 雪花散开的同时新关卡就露出来了，不需要真的做交叉淡化。
// 节点自身不透明时它就是一块白噪，所以强度只由 modulate 控制，着色器里不再另留 alpha 参数。
//
// 噪点按格子生成：同一格（默认 3px 见方）在整个「帧」内是同一个值，
// 帧号用 TIME 量化到 rate 次/秒，这样才是一帧一帧跳的雪花，而不是每帧都在抖的平滑噪声。
// 另外三样让画面更像模拟信号：同列相邻格互相掺一点（竖向拖影）、
// 偶尔整行发亮（横向撕裂）、一条缓慢滚过的亮带。

uniform float rate : hint_range(4.0, 60.0) = 24.0;
// 一格多大（像素）。这个尺寸下和像素美术同档，切太细会糊成灰
uniform float cell_px : hint_range(1.0, 8.0) = 2.0;
// 这层盖住的矩形尺寸（像素）。格子按它切，面板缩放时要由脚本同步
uniform vec2 resolution = vec2(480.0, 264.0);
// 亮粒的颜色：用界面那支奶油白，不用纯白，免得在一屏暗色里刺眼
uniform vec4 fleck_color : source_color = vec4(0.921569, 0.929412, 0.913725, 1.0);
// 噪点最暗的那一档
uniform vec4 base_color : source_color = vec4(0.058824, 0.07451, 0.105882, 1.0);
// 竖向拖影强度：0 = 独立的雪花点，1 = 整列一条
uniform float smear : hint_range(0.0, 1.0) = 0.4;
// 横向撕裂的概率（每帧每行）。0 就关掉
uniform float tear : hint_range(0.0, 0.2) = 0.03;
// 对比度：把噪点往两头拉，中间灰少一点，雪花才跳
uniform float contrast : hint_range(0.5, 3.0) = 1.35;
// 滚动亮带的强度
uniform float roll : hint_range(0.0, 0.5) = 0.08;

// 顶点色（节点的 color / modulate）在这里取：fragment 的 COLOR 进来时已经是贴图 × 顶点色，
// 直接拿来再乘会把颜色平方一遍
varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	// 帧号：量化到 rate，雪花才会一格一格地跳
	float frame = floor(TIME * rate);

	vec2 px = UV * max(resolution, vec2(1.0));
	vec2 cell = floor(px / max(cell_px, 1.0));

	float n = hash21(cell + vec2(frame * 17.0, frame * 7.0));

	// 竖向拖影：同一列按行号减半的键再取一次，和本格混一混
	float col_key = hash21(vec2(floor(cell.x * 0.5), frame * 3.0));
	n = mix(n, col_key, smear * 0.5);

	// 横向撕裂：整行一帧内随机发亮
	float row_key = hash21(vec2(floor(cell.y), frame));
	float tear_line = step(1.0 - tear, row_key);
	n = mix(n, max(n, 0.85), tear_line);

	// 对比度：以 0.5 为轴往两头拉
	n = clamp((n - 0.5) * contrast + 0.5, 0.0, 1.0);
	n = pow(n, 1.15);

	// 滚动亮带：一条很窄的亮缝慢慢往上走
	float band = pow(max(0.0, sin((UV.y + TIME * 0.18) * 6.2831853)), 24.0) * roll;
	n = clamp(n + band, 0.0, 1.0);

	vec3 rgb = mix(base_color.rgb, fleck_color.rgb, n);
	COLOR = vec4(rgb * v_modulate.rgb, v_modulate.a);
}
