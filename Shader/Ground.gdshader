shader_type canvas_item;

// 地面材质：给那条 16px 高的地形条带做出「厚度」，而不是一张纸片。
//
// 只表现，不参与碰撞 —— 碰撞体还是关卡里手画的那个多边形，规则语言也只认它。
//
// 两件事：
//   1. 上沿一条亮边（素材自己的橙 #ff7918），往下 8px 渐隐 —— 像被光打到的地表；
//   2. 下沿压暗，最底 1px 暗红描边，取 IDE 标题栏那支红，和界面的 1-bit 配色对上。
//
// 纵向坐标的两个坑：
//   - TextureRect 的 UV 是「图集坐标」（整张 1024x1440 里的 0~1），不是这块地形的 0~1，
//     所以本地像素 y 要用 uv_scale / uv_offset 从 UV 换回来，不能直接乘高度；
//   - canvas_item 的 fragment 里 VERTEX 是屏幕坐标，相机一缩放上沿就跑偏，所以也不用它。
// 两者都由 Scripts/Props/Ground.gd 按实例的贴图和矩形高度写进来。

// 图集高度、这块地形在图集里的顶边
uniform float uv_scale = 1440.0;
uniform float uv_offset = 416.0;
// 地面矩形的高度（本地像素）；有几关把 offset_top / offset_bottom 调过，不是 16
uniform float height_px : hint_range(1.0, 256.0) = 16.0;

// 上沿亮边
uniform vec4 top_color : source_color = vec4(1.0, 0.4745, 0.0941, 1.0);
uniform float top_px : hint_range(0.0, 16.0) = 1.0;
// 亮边往下的渐隐宽度与强度；强度 0 就只剩一条亮线
uniform float fade_px : hint_range(0.0, 64.0) = 8.0;
uniform float fade_strength : hint_range(0.0, 1.0) = 0.55;

// 底部压暗
uniform vec4 shadow_color : source_color = vec4(0.0196, 0.0196, 0.0235, 1.0);
uniform float shadow_px : hint_range(0.0, 32.0) = 5.0;
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.8;

// 底边那 1px 描边（IDE 标题栏的暗红）
uniform vec4 outline_color : source_color = vec4(0.4588, 0.1412, 0.2196, 1.0);
uniform float outline_px : hint_range(0.0, 8.0) = 1.0;

void fragment() {
	// 和默认 canvas 着色器一样：贴图 × 顶点色 / modulate
	vec4 col = texture(TEXTURE, UV) * COLOR;

	float h = max(height_px, 1.0);
	// 本地像素坐标：0 在矩形上沿，h 在下沿
	float y = clamp(UV.y * uv_scale - uv_offset, 0.0, h);
	float from_bottom = h - y;

	// 上沿亮边
	if (top_px > 0.0 && y < top_px) {
		col.rgb = mix(col.rgb, top_color.rgb, top_color.a);
	}

	// 亮边往下渐隐：k 从 1 掉到 0，平方一下收得更快，不会糊成一片橙
	if (fade_px > 0.0 && y >= top_px && y < top_px + fade_px) {
		float k = 1.0 - (y - top_px) / fade_px;
		col.rgb = mix(col.rgb, top_color.rgb, k * k * fade_strength);
	}

	// 底部压暗
	if (shadow_px > 0.0 && from_bottom < shadow_px) {
		float k = 1.0 - from_bottom / shadow_px;
		col.rgb = mix(col.rgb, shadow_color.rgb, k * shadow_strength);
	}

	// 最底那 1px 暗红描边压在压暗之上，保证看得见
	if (outline_px > 0.0 && from_bottom <= outline_px) {
		col.rgb = mix(col.rgb, outline_color.rgb, outline_color.a);
	}

	COLOR = col;
}
