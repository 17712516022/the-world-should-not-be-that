class_name ViewportBackground
extends Control

## 子视口背景：一层底色 + 一张能无限平铺、一直滚动的纹样。
##
## 纹样铺满整块面板，采样坐标在着色器里用 fract 折回，所以往任何方向滚都不会露边，
## 也不需要把 TextureRect 摆得比屏幕大。滚动由两部分叠起来：
##   - scroll_speed：自己匀速走，相当于旧版的 drift 动画，但滚满一圈不会跳回起点；
##   - parallax：跟着本视口的 2D 相机反向移动，关卡里角色走动时背景有纵深，
##     不会像贴死在屏幕上的墙纸。没有相机（比如标题预览）时就只有匀速那一份。
##
## 换纹样：直接在实例上改 Pattern.texture，着色器采样的是节点自己的 TEXTURE。
## 换颜色 / 格子大小：改下面的导出属性，_ready 时写进材质。

## 每秒滚多少像素（正值：纹样往左走）。默认约等于旧动画的 480px / 90s
@export var scroll_speed := Vector2(6.0, 0.0)

## 相机移动 1 像素时，纹样反向移动多少。0 = 完全不动，1 = 和世界同速
@export var parallax := Vector2(0.3, 0.15)

## 一格纹样占多少屏幕像素（保持贴图宽高比：160:144 → 480:432）
@export var tile_size := Vector2(480.0, 432.0):
	set(value):
		tile_size = value
		_push_tile_size()

## 纹样的乘色（以前写在 Pattern.modulate 上）
@export var tint := Color(0.3, 0.36, 0.32, 1.0):
	set(value):
		tint = value
		_push_tint()

@onready var pattern: TextureRect = %Pattern

var _offset := Vector2.ZERO
var _material: ShaderMaterial


func _ready() -> void:
	_material = pattern.material as ShaderMaterial
	if _material == null:
		push_warning("ViewportBackground：Pattern 上没有 ShaderMaterial，背景不会滚动")
		return
	_push_tile_size()
	_push_tint()
	_apply()


func _process(delta : float) -> void:
	if _material == null:
		return
	_offset = Vector2(
		fposmod(_offset.x + scroll_speed.x * delta, tile_size.x),
		fposmod(_offset.y + scroll_speed.y * delta, tile_size.y))
	_apply()


## 相机位置每帧现取，不做缓存：换关、相机瞬移、复位都能立刻跟上
func _apply() -> void:
	var follow := Vector2.ZERO
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		follow = camera.get_screen_center_position() * parallax

	# 再按一格折回一次：滚动量永远停在 [0, tile) 里，跑多久都不会掉浮点精度
	var total := _offset + follow
	_material.set_shader_parameter("scroll", Vector2(
		fposmod(total.x, tile_size.x),
		fposmod(total.y, tile_size.y)))


func _push_tile_size() -> void:
	if _material != null:
		_material.set_shader_parameter("tile_size", tile_size)


func _push_tint() -> void:
	if _material != null:
		_material.set_shader_parameter("tint", tint)
