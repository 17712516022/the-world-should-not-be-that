shader_type canvas_item;

// 结果反馈用的径向光：一个从中心扩散的圆环 + 中心一团柔光。
// 成功时圆环往外走（辉光扩散），失败时 ring_radius 定在 0、只留中心红光。
// 整屏铺一层，靠 center 指定发光点在屏幕上的位置。

uniform vec4 glow_color : source_color = vec4(0.494, 0.847, 0.529, 1.0);
uniform vec2 center = vec2(0.5, 0.5);
uniform float ring_radius : hint_range(0.0, 2.0) = 0.0;
uniform float ring_width : hint_range(0.005, 0.5) = 0.05;
uniform float intensity : hint_range(0.0, 2.0) = 1.0;
// 中心那团柔光的强度，失败时给 0 就只剩环
uniform float core_strength : hint_range(0.0, 1.0) = 0.35;
// 屏幕宽高比，保证圆环是正圆而不是椭圆
uniform float aspect = 1.0;

void fragment() {
	vec2 p = (UV - center) * vec2(aspect, 1.0);
	float d = length(p);

	float ring = 1.0 - smoothstep(0.0, ring_width, abs(d - ring_radius));
	float core = (1.0 - smoothstep(0.0, 0.5, d)) * core_strength;

	float alpha = (ring + core) * intensity;
	COLOR = vec4(glow_color.rgb, clamp(alpha, 0.0, 1.0) * glow_color.a);
}
