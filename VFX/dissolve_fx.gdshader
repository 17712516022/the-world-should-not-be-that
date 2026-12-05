shader_type canvas_item;

// 换关用的 1-bit 方块溶解。
//
// 画面按 cell_size 切成硬边方格，每格算一个「翻黑时刻」flip_at：
// 边缘 → 中心的径向项（边缘先翻）和 4x4 Bayer 有序抖动按 dither 混合，边沿就会碎。
// progress 从 0 涨到 1 = 从四周往里把画面吃掉（收关）；
// progress 从 1 落回 0 = 从中间往外一格一格长回来（开新关）。
//
// 前沿的红边不是另做一层：某一格已经翻黑、四邻里还有没翻的，它就染成暗红。
// 这样红边正好一格宽、跟着碎边一起走，而且 progress 走到两头时没有交界，红边自己就没了，
// 不需要额外做淡出。整屏盖死那一帧（progress = 1）是纯黑，换关卡节点就藏在那一帧里。

// 盖住画面的颜色：和 IDE 的底色同一档，深藏青
uniform vec4 veil_color : source_color = vec4(0.019608, 0.023529, 0.039216, 1.0);
// 溶解前沿的一圈红：和编译失败那个红叉同一档
uniform vec4 edge_color : source_color = vec4(0.902, 0.243, 0.267, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
// 画面尺寸（像素）。格子按它切，面板缩放 / IDE 收起铺满时要同步
uniform vec2 resolution = vec2(824.0, 435.0);
// 一格多大。1-bit 界面里格子太小会糊成渐变、太大像马赛克，8 左右和像素美术同档
uniform float cell_size : hint_range(4.0, 64.0) = 8.0;
// 抖动权重：0 = 纯从边缘往里推成一个圆，1 = 纯碎块随机
uniform float dither : hint_range(0.0, 1.0) = 0.1;
// 前沿红边只取翻黑时刻最靠后的那一层（阈值轴上的宽度），不然整条抖动的边都会被染红
uniform float rim_width : hint_range(0.0, 0.2) = 0.03;
// 边界的起伏：把径向距离按角度揉一下，形状才不是正圆
uniform float wobble : hint_range(0.0, 0.5) = 0.14;

// 2x2 / 4x4 Bayer 有序抖动矩阵，用算术式拼出来，不写查找表。
// bayer4 的值域是 [0, 15/16]，乘 16/15 拉满到 1.0，progress = 1 时最后一格也能翻黑。
float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

float bayer4(vec2 a) {
	return (bayer2(a * 0.5) * 0.25 + bayer2(a)) * (16.0 / 15.0);
}

// 某一格的翻黑时刻。uv 传这一格的格心，径向项才按格子算而不是按像素算，
// 一格里所有像素拿到同一个值，边沿才是一格一格的硬边。
float flip_at(vec2 cell_index, vec2 uv) {
	float aspect = resolution.x / max(resolution.y, 1.0);
	vec2 d = (uv - 0.5) * 2.0;
	d.x *= aspect;
	// 0 = 画面中心，1 = 最远的角；边缘先翻，中心最后翻
	float r = clamp(length(d) / max(length(vec2(aspect, 1.0)), 0.0001), 0.0, 1.0);
	// 按角度揉一下径向距离：边界长出几个不规则的湾，不至于是一个正圆
	float theta = atan(d.y, d.x);
	r = clamp(r * (1.0 + wobble * (sin(theta * 3.0 + 1.1) + 0.6 * sin(theta * 5.0 - 0.4))), 0.0, 1.0);
	return mix(1.0 - r, bayer4(cell_index), dither);
}

void fragment() {
	vec2 cell = floor(UV * resolution / cell_size);
	vec2 uv = (cell + 0.5) * cell_size / resolution;
	float mine = flip_at(cell, uv);

	// 已经翻黑的格子（progress = 0 时一格都不该翻）
	bool covered = progress > 0.0 && mine <= progress;

	// 四邻还有没翻的就是前沿；再卡一层 rim_width，红边就只有贴着边界的一格
	vec2 step_uv = cell_size / resolution;
	vec2 dx = vec2(step_uv.x, 0.0);
	vec2 dy = vec2(0.0, step_uv.y);
	bool frontier = mine > progress - rim_width;
	bool rim = covered && frontier
			&& (flip_at(cell + vec2(1.0, 0.0), uv + dx) > progress
			|| flip_at(cell - vec2(1.0, 0.0), uv - dx) > progress
			|| flip_at(cell + vec2(0.0, 1.0), uv + dy) > progress
			|| flip_at(cell - vec2(0.0, 1.0), uv - dy) > progress);

	// 没轮到的格子透明，露出下面的画面；翻黑的是深藏青，前沿那一圈是暗红
	COLOR = covered ? vec4(rim ? edge_color.rgb : veil_color.rgb, 1.0) : vec4(0.0);
}
