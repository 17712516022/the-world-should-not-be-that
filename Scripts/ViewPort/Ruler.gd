class_name ViewportRuler extends Control

## 子视口上沿 / 左沿的世界坐标刻度尺。
##
## 刻度跟着相机滚动，数字是该刻度线对应的世界 x / y，用来读
## “这堵墙大概在 x=100”“跳起来大概多高”这种量。只画、不接收输入。
##
## 世界坐标从子视口的 canvas_transform 反算，不依赖 Camera2D 节点：
## 相机平滑、zoom、限制怎么改，尺子都跟着走。

## 刻度尺厚度（像素）
const BAND := 22.0
## 两根刻度之间至少留这么多屏幕像素，不够就换更大的刻度间隔
const MIN_TICK_GAP := 34.0
## 备选的世界刻度间隔（像素）
const STEPS := [50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0]
## 每隔几个小刻度标一个数字
const LABEL_EVERY := 2

const FONT_SIZE := 9

const COLOR_BG := Color(0.118, 0.118, 0.118, 0.86)
const COLOR_BORDER := Color(0.24, 0.25, 0.28, 1.0)
const COLOR_TICK := Color(0.55, 0.6, 0.66, 0.9)
const COLOR_MINOR_TICK := Color(0.36, 0.4, 0.45, 0.9)
const COLOR_LABEL := Color(0.72, 0.77, 0.82, 1.0)
const COLOR_ZERO := Color(1.0, 0.85, 0.3, 1.0)

## level 组里的子视口（SubViewport.tscn 里就是它自己）
var _viewport: SubViewport
var _last_transform := Transform2D()
var _last_size := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	_viewport = _find_viewport()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not is_instance_valid(_viewport):
		_viewport = _find_viewport()
		if _viewport == null:
			return

	var xf := _viewport.get_canvas_transform()
	if xf != _last_transform or size != _last_size:
		_last_transform = xf
		_last_size = size
		queue_redraw()


func _find_viewport() -> SubViewport:
	return get_tree().get_first_node_in_group("level") as SubViewport


func _draw() -> void:
	if not is_instance_valid(_viewport) or size.x <= 0.0 or size.y <= 0.0:
		return

	var xf := _viewport.get_canvas_transform()
	var font := get_theme_default_font()
	var scale := maxf(absf(xf.x.x), 0.0001)
	var step := float(STEPS[STEPS.size() - 1])
	for candidate in STEPS:
		if float(candidate) * scale >= MIN_TICK_GAP:
			step = float(candidate)
			break
	var label_step := step * LABEL_EVERY

	# 两条带子
	draw_rect(Rect2(0, 0, size.x, BAND), COLOR_BG, true)
	draw_rect(Rect2(0, 0, BAND, size.y), COLOR_BG, true)
	draw_line(Vector2(0, BAND), Vector2(size.x, BAND), COLOR_BORDER, 1.0)
	draw_line(Vector2(BAND, 0), Vector2(BAND, size.y), COLOR_BORDER, 1.0)

	var inv := xf.affine_inverse()

	# 上沿：世界 x
	var left := (inv * Vector2(0, 0)).x
	var right := (inv * Vector2(size.x, 0)).x
	var x := ceilf(left / step) * step
	while x <= right:
		var sx := (xf * Vector2(x, 0)).x
		if sx >= BAND:
			_draw_top_tick(font, sx, x, label_step)
		x += step

	# 左沿：世界 y
	var top := (inv * Vector2(0, 0)).y
	var bottom := (inv * Vector2(0, size.y)).y
	var y := ceilf(top / step) * step
	while y <= bottom:
		var sy := (xf * Vector2(0, y)).y
		if sy >= BAND:
			_draw_left_tick(font, sy, y, label_step)
		y += step


func _draw_top_tick(font: Font, sx: float, value: float, label_step: float) -> void:
	var zero := is_zero_approx(value)
	var labelled := zero or is_zero_approx(fmod(value, label_step))
	var color := COLOR_ZERO if zero else (COLOR_TICK if labelled else COLOR_MINOR_TICK)
	var height := 8.0 if labelled else 4.0

	draw_line(Vector2(sx, BAND - height), Vector2(sx, BAND), color, 1.0)
	if not labelled:
		return

	var text := str(int(roundf(value)))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	# 贴右边的那根刻度，数字会跑出面板，只留刻度不写字
	if sx + 3.0 + width > size.x - 1.0:
		return
	draw_string(font, Vector2(sx + 3, 3.0 + font.get_ascent(FONT_SIZE)), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)


func _draw_left_tick(font: Font, sy: float, value: float, label_step: float) -> void:
	var zero := is_zero_approx(value)
	var labelled := zero or is_zero_approx(fmod(value, label_step))
	var color := COLOR_ZERO if zero else (COLOR_TICK if labelled else COLOR_MINOR_TICK)
	var width := 8.0 if labelled else 4.0

	draw_line(Vector2(BAND - width, sy), Vector2(BAND, sy), color, 1.0)
	if not labelled:
		return

	var text := str(int(roundf(value)))
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	# 数字以刻度线为中心上下排开；贴边的那根会跑出面板，只留刻度
	var start_y := sy - text_width * 0.5
	if start_y < BAND + 1.0 or start_y + text_width > size.y - 1.0:
		return
	# 竖尺的数字转 90°，从刻度线往下读
	draw_set_transform(Vector2(2, start_y), PI / 2.0)
	draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
	draw_set_transform(Vector2.ZERO, 0.0)
