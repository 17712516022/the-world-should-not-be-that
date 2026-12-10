shader_type canvas_item;

// 老旧电视机：给子视口那张渲染图套一层「鱼眼 + 摩尔纹」。
//
// 挂法：ShaderMaterial 放在 SubViewportContainer 上（Scene/ViewPort/SubViewport.tscn 的
// ViewportFrame）。SubViewportContainer 本身就是拿子视口的贴图画一块矩形，
// 所以 canvas_item 的 TEXTURE 正好是那张渲染图、UV 是这块矩形的 0~1 ——
// 整套效果只落在游戏画面上。同级的 HUD（刻度尺、两个按钮、暂停菜单、溶解层）
// 是主视口里的兄弟节点，画在这个容器外面，不会被一起掰弯。
//
// 两件事为主：
//   1. 鱼眼 —— 画面往中间鼓成一坨，四条边被压薄，直线在边上弯出去；
//   2. 摩尔纹 —— 两层间距差一点的栅格叠在一起，拍频长出一大片会爬的菱形花纹。
//
// 做法上刻意不裁边：畸变按「方框的切比雪夫半径」算，四边中点和四个角都钉在原位，
// 只把中间的部分放大、靠边的部分压薄。代价是这不太像真正的圆筒鱼眼镜头，
// 但好处是画面一点都不外溢，关卡边角的碰撞体不会被挤出画面。
// 真要看圆形的鱼眼，把 fisheye 推到 1.0 以上、再把 corner_px 一起加大即可。
//
// 默认值是「一眼看得出来、又不挡读题」的一档：这游戏的玩法是拿肉眼量碰撞体，
// 所以默认留了一点扫描线、但抖和噪接近 0。觉得不够旧就把 fisheye / moire_strength 往上加。

// ---- 鱼眼 ----

// 子视口的像素尺寸（要和 SubViewport.size 一致），色差、光晕、摩尔纹的间距都按它算
uniform vec2 source_size = vec2(816.0, 427.0);
// 鼓包强度：0 = 不鼓；0.2 轻微；0.5 明显；1.0 以上像贴着球面看
uniform float fisheye : hint_range(0.0, 2.0) = 0.55;
// 整体缩放：略大于 1 会多露出一点边缘（鼓包把边缘压薄后看着更满）
uniform float fisheye_zoom : hint_range(0.85, 1.25) = 1.02;
// 玻璃圆角（像素）：把四个角切圆，像显像管罩子的内缘
uniform float corner_px : hint_range(0.0, 64.0) = 8.0;
// 管子边缘那条黑边的柔化宽度（UV）
uniform float edge_soft : hint_range(0.0, 0.02) = 0.003;

// ---- 摩尔纹 ----

// 第一层栅格的线距（像素）。低于 2.5 会在缩放时糊成一片噪点
uniform float moire_pitch : hint_range(2.0, 16.0) = 3.0;
// 第二层比第一层密多少：0.02 就是 3.0 → 3.06，拍频的花纹大约有一百多像素宽
uniform float moire_beat : hint_range(0.002, 0.3) = 0.035;
// 第二层栅格相对第一层斜多少（弧度）。斜着叠才有菱形，正着叠只有竖条
uniform float moire_angle : hint_range(0.0, 0.6) = 0.14;
// 花纹的深浅
uniform float moire_strength : hint_range(0.0, 1.0) = 0.30;
// 花纹自己慢慢爬（0 就钉住不动，看久了会像屏幕坏了）
uniform float moire_drift : hint_range(0.0, 2.0) = 0.35;
// 三通道错开多少像素：> 0 时花纹会带彩色，像拍屏时拍出来的彩条
uniform float moire_split : hint_range(0.0, 3.0) = 0.8;

// ---- 其余显像管的痕迹（都压得比较轻）----

// 扫描线行数：默认按半分辨率（427 / 2）来，窗口缩放时线也不会跟着变粗
uniform float scanline_count : hint_range(0.0, 1200.0) = 213.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.10;
// 色差（像素）：RGB 三个电子束没对齐，越靠边越明显
uniform float chromatic : hint_range(0.0, 4.0) = 0.7;
// 光晕：亮的地方往四周溢一点，像荧光粉自己发的光
uniform float glow : hint_range(0.0, 2.0) = 0.30;
uniform float glow_threshold : hint_range(0.0, 1.0) = 0.5;
// 一条很慢往下走的亮带（刷新留下的滚动条）
uniform float roll_strength : hint_range(0.0, 0.5) = 0.04;
uniform float roll_speed = 0.08;
// 整体亮度的轻微呼吸，别调大，大了像在闪灯
uniform float flicker : hint_range(0.0, 0.5) = 0.015;
// 磷光底噪
uniform float grain : hint_range(0.0, 0.4) = 0.025;

// ---- 画面 ----

uniform float vignette : hint_range(0.0, 1.0) = 0.45;
uniform float brightness : hint_range(0.0, 2.0) = 1.05;
// 黑位抬一点：纯黑的地方也有一层很淡的磷光，不是死黑
uniform float lift : hint_range(0.0, 0.3) = 0.018;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);


// 一帧噪点用的白噪声
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// 一条栅格：沿 dir 方向的正弦明暗，返回 0~1
float grating(vec2 px, vec2 dir, float pitch, float phase) {
	return 0.5 + 0.5 * cos(dot(px, dir) / max(pitch, 0.01) * 6.2831853 + phase);
}

// 两层栅格相乘：各自的高频被抵消，剩下的是两者频率差的拍频 —— 那就是摩尔纹
float moire_at(vec2 px, float t) {
	vec2 dir_b = vec2(cos(moire_angle), sin(moire_angle));
	float a = grating(px, vec2(1.0, 0.0), moire_pitch, t);
	float b = grating(px, dir_b, moire_pitch * (1.0 + moire_beat), t * 1.7);
	return a * b;
}

// 顶点色（modulate）在这里取：fragment 里的 COLOR 进来时已经乘过贴图了，
// 直接在片元里再乘一次 COLOR 等于把整张贴图平方一遍，画面会整体压暗
varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}


void fragment() {
	vec2 res = max(source_size, vec2(1.0));
	vec2 texel = 1.0 / res;

	// 1. 鱼眼。把 UV 拉到 -1~1，用「方框半径」max(|x|,|y|) 当畸变半径：
	//    半径 1 处的系数正好是 1，所以四边和四角都在原位，画面不外溢；
	//    半径 0.5 处采样点被拉回中心，那一圈的内容就放大了 —— 鼓包就是这么来的。
	vec2 n = (UV - 0.5) * 2.0;
	float r = max(abs(n.x), abs(n.y));
	vec2 unit_dir = n / max(r, 0.0001);
	float bulge = (1.0 + fisheye * r * r) / (1.0 + fisheye);
	vec2 suv = unit_dir * (r * bulge * fisheye_zoom) * 0.5 + 0.5;

	vec4 base = texture(TEXTURE, suv);

	// 2. 色差：红蓝分开取，绿留中间。偏移量随半径长，边上的紫边才是"没调好"的样子
	float ca = chromatic * texel.x * (0.25 + r * r);
	vec3 col;
	col.r = texture(TEXTURE, suv + vec2(ca, 0.0)).r;
	col.g = base.g;
	col.b = texture(TEXTURE, suv - vec2(ca, 0.0)).b;

	// 3. 光晕：上下左右各取一次，超过阈值的亮部溢出来，四个点就够，别做成高斯糊
	vec2 halo_step = texel * 2.5;
	vec3 halo = texture(TEXTURE, suv + vec2(halo_step.x, 0.0)).rgb;
	halo += texture(TEXTURE, suv - vec2(halo_step.x, 0.0)).rgb;
	halo += texture(TEXTURE, suv + vec2(0.0, halo_step.y)).rgb;
	halo += texture(TEXTURE, suv - vec2(0.0, halo_step.y)).rgb;
	halo *= 0.25;
	col += max(halo - vec3(glow_threshold), vec3(0.0)) * glow;

	// 4. 摩尔纹。坐标用畸变后的像素位置，花纹才是顺着鼓包弯的。
	//    三个通道各错开一点，花纹就会泛出彩色 —— 拍屏时的彩条就是这么来的。
	vec2 px = suv * res;
	float t = TIME * moire_drift;
	vec3 mo = vec3(
		moire_at(px, t),
		moire_at(px + vec2(moire_split, moire_split * 0.4), t),
		moire_at(px + vec2(moire_split * 2.0, moire_split * 0.8), t)
	);
	// 两层栅格相乘的均值是 0.25，减掉它才是围绕 1 的明暗摆动
	mo = 1.0 + (mo - 0.25) * moire_strength * 3.0;
	// 亮度和色度分开控：花纹的明暗始终在，彩边只跟着 moire_split 走
	float mo_luma = dot(mo, vec3(0.3333));
	vec3 moire_rgb = mix(vec3(mo_luma), mo, clamp(moire_split / 3.0, 0.0, 1.0));
	col *= moire_rgb;

	// 5. 扫描线：一行亮一行暗。用 cos 的平方，亮行窄、暗行宽，更像电子束扫过去
	float wave = 0.5 + 0.5 * cos(suv.y * scanline_count * 6.2831853);
	float scan = 1.0 - scanline_strength * (1.0 - wave * wave);
	col *= scan;

	// 6. 滚动亮带：一条窄的 sin 峰慢慢往下走
	float band = pow(max(0.0, sin((suv.y - TIME * roll_speed) * 6.2831853)), 16.0);

	// 7. 闪烁与底噪：两个不同频率的正弦相乘，出来的不是规律闪
	float flick = 1.0 + flicker * sin(TIME * 21.0) * sin(TIME * 5.7);
	float noise = hash12(suv * res + vec2(TIME * 61.0, TIME * 37.0));

	// 8. 圆角玻璃罩：像素空间里的圆角矩形 SDF，边上一像素过渡。
	//    后面那个 min 不能省：少了它，盒子内部算出来恒等于 0，整屏会统一压掉一半亮度
	vec2 q = abs(suv - 0.5) * res - (res * 0.5 - vec2(corner_px));
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner_px;
	float glass = 1.0 - smoothstep(-1.0, 1.0, sd);

	// 出了管子（放大到画面外）就是黑的
	float border = min(min(suv.x, 1.0 - suv.x), min(suv.y, 1.0 - suv.y));
	float tube = smoothstep(0.0, max(edge_soft, 0.0001), border) * glass;

	// 9. 暗角：按方框半径压，四个角一起沉下去
	float vig = 1.0 - vignette * pow(clamp(r, 0.0, 1.0), 2.5);

	vec3 rgb = col * tube * vig * (1.0 + roll_strength * band) * flick;
	rgb = rgb * brightness + lift;
	rgb += (noise - 0.5) * grain;
	rgb *= tint.rgb;

	// 最后乘上 modulate：alpha 用贴图自己的透明度，和默认 canvas 着色器一致
	COLOR = vec4(clamp(rgb, 0.0, 1.0) * v_modulate.rgb, base.a * v_modulate.a);
}
