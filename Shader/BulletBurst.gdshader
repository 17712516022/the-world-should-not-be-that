shader_type canvas_item;
render_mode blend_mix;

// 子弹撞到物理体时的爆开效果：中心白热一闪 → 冲击环外扩 → 一圈火花往后拖彗尾。
// 形状全部按 UV 算，方形贴图（icon.svg）只当画布用，progress 由 BulletBurst.gd 从 0 tween 到 1。

// 0 = 刚炸开，1 = 收干净（这一帧应该整片透明）
uniform float progress : hint_range(0.0, 1.0) = 0.0;

uniform vec4 core_color : source_color = vec4(1.0, 0.976471, 0.878431, 1.0);
uniform vec4 ring_color : source_color = vec4(1.0, 0.65098, 0.176471, 1.0);
uniform vec4 spark_color : source_color = vec4(0.901961, 0.243137, 0.266667, 1.0);

// 中心那团的半径（UV 比例，0.5 就是半个方框）
uniform float core_size : hint_range(0.05, 0.8) = 0.32;
// 冲击环的线宽，越往外越细
uniform float ring_width : hint_range(0.01, 0.4) = 0.04;
// 火花根数（外层长火花）
uniform float spark_count : hint_range(4.0, 64.0) = 18.0;
// 长火花能飞多远
uniform float spark_length : hint_range(0.1, 1.2) = 0.82;
// 火花有多细：越大越锐
uniform float spark_sharpness : hint_range(1.0, 8.0) = 3.0;
// 有多少比例的方向真的喷火花（留空档，才看得出是一根根而不是一圈糊光）
uniform float spark_density : hint_range(0.1, 1.0) = 0.72;
// 每次爆开换个数，火花的长短和亮度就不一样
uniform float seed = 0.0;

float hash11(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

// 一圈火花里的某几根：角度方向上按 cell 分格，空格子不喷；
// 半径方向上是一颗往外飞的彗星头 + 往后衰减的尾巴。
float spikes(vec2 p, float d, float angle01, float count, float length_scale, float sharp, float offset, float t) {
	float rep = angle01 * count;
	float cell = floor(rep);
	float f = fract(rep) - 0.5;
	float rnd = hash11(cell + offset);

	// 这个方向喷不喷：留出空档，火花才不会连成一圈
	float active = step(1.0 - spark_density, hash11(cell + offset + 11.0));

	// 离这一根的中线越远越暗，pow 越尖
	float narrow = pow(max(1.0 - abs(f) * 2.0, 0.0), sharp);

	// 每根自己的长度，飞出去的速度也按 t 缓一下
	float len = spark_length * length_scale * mix(0.45, 1.0, rnd);
	float head = mix(0.10, len, pow(t, 0.5));
	float behind = head - d;
	float comet = behind >= 0.0 ? exp(-behind * 6.0) : 0.0;

	return active * narrow * comet * mix(0.55, 1.0, rnd);
}

void fragment() {
	// p 是 -1..1 的方框坐标，d 是到中心的距离
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float t = clamp(progress, 0.0, 1.0);
	float fade = 1.0 - t;
	float angle01 = atan(p.y, p.x) / TAU + 0.5;

	// 中心闪光：起手最亮，迅速收小
	float core_r = core_size * mix(0.5, 1.15, t);
	float core = pow(max(1.0 - smoothstep(0.0, core_r, d), 0.0), 2.2) * pow(fade, 1.6);

	// 冲击环：先冲得快、后面慢下来，同时变细变淡（只是衬底，别抢了火花）
	float r = mix(0.10, 1.02, pow(t, 0.5));
	float w = ring_width * mix(1.0, 0.25, t);
	float ring = (1.0 - smoothstep(0.0, w, abs(d - r))) * fade * fade * fade;

	// 火花分两层：外层长而稀（一根根针），内层短而密（贴着中心的碎光）
	float sparks = spikes(p, d, angle01, spark_count, 1.0, spark_sharpness, 0.0, t)
			+ 0.5 * spikes(p, d, angle01, spark_count * 2.0, 0.40, spark_sharpness * 1.4, 37.0, t);
	sparks *= fade * fade;

	// 刚炸开那一两帧补一层白热，过了就没了
	float hot = pow(max(1.0 - smoothstep(0.0, core_size * 0.75, d), 0.0), 3.0)
			* max(1.0 - t * 3.5, 0.0);

	// 火花颜色从奶白慢慢退到暖红，越到后面越像冷却下来的碎屑
	vec3 spark_rgb = mix(core_color.rgb, spark_color.rgb, t);
	vec3 rgb = core_color.rgb * core
			+ ring_color.rgb * ring * 0.45
			+ spark_rgb * sparks * 1.35
			+ vec3(1.0) * hot * 0.9;

	float alpha = core + ring * 0.45 + sparks + hot;
	if (alpha <= 0.002) {
		COLOR = vec4(0.0);
	} else {
		// 几层叠在一起时按总量归一到权重平均色，避免中心被加成死白
		COLOR = vec4(rgb / alpha, clamp(alpha, 0.0, 1.0));
	}
}
