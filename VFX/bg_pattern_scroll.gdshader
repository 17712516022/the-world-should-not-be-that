shader_type canvas_item;

// 背景纹样：铺满面板 + 无限平铺 + 一直滚动。
//
// 采样坐标用 fract 折回 0..1，所以往任何方向滚都不会露出面板边，
// 也不用把 TextureRect 摆得比屏幕大（旧做法是靠 480px 的横向余量，纵向一滚就露底）。
//
// 采样的是节点自己的 TEXTURE，换纹样直接改 Pattern.texture 即可，
// 实例上覆盖贴图（比如 demo 关换成一朵云）也照常生效。

// 当前滚动偏移（像素）。由 ViewportBackground.gd 每帧写：自行匀速 + 相机视差
uniform vec2 scroll = vec2(0.0);

// 一格纹样占多少屏幕像素。按贴图宽高比给（160:144 → 480:432），宽高可以不一样
uniform vec2 tile_size = vec2(480.0, 432.0);

// 纹样的乘色（原来写在 Pattern.modulate 上）
uniform vec4 tint : source_color = vec4(1.0);


void fragment() {
	// 用屏幕像素坐标而不是 UV：面板尺寸变了格子还是这么大，不会跟着拉伸
	vec2 uv = fract((FRAGCOORD.xy + scroll) / tile_size);
	vec4 tex = texture(TEXTURE, uv);
	COLOR = vec4(tex.rgb * tint.rgb, tex.a * tint.a);
}
