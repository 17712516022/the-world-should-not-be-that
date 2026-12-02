class_name ViewportRuler extends Control

## 子视口上沿 / 左沿的世界坐标刻度尺。
##
## 刻度跟着相机滚动，数字是该刻度线对应的世界 x / y，用来读
## “这堵墙大概在 x=100”“跳起来大概多高”这种量。只画、不接收输入。
##
## 世界坐标从子视口的 canvas_transform 反算，不依赖 Camera2D 节点：
## 相机平滑、zoom、限制怎么改，尺子都跟着走。
##
## 画法上跟 IDE 走同一套 1-bit 调色板：暗底 + 奶油白发丝线，
## 刻度按屏幕像素取整对齐，避免 1px 线落在两个像素之间发灰。

## 刻度尺厚度（像素）
const BAND := 22.0
## 所有刻度线的落脚点（带子内侧那一行像素）
const TICK_BASE := BAND - 1.0
## 两根刻度之间至少留这么多屏幕像素，不够就换更大的刻度间隔
## （字号 12 的数字比较宽，留够 48 才不会和相邻标签挤在一起）
const MIN_TICK_GAP := 48.0
## 备选的世界刻度间隔（像素）
const STEPS := [50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0]
## 每隔几个小刻度标一个数字
const LABEL_EVERY := 2

## 12 是 VonwaonBitmap 的设计字号，只有 12 的倍数才不糊
const FONT_SIZE := 12
const UNIT_FONT_SIZE := 12

## 1-bit 调色板：和 IDE 的暗底 / 奶油白 / 暗红一致
const COLOR_BG := Color(0.027, 0.031, 0.047, 0.85)
const COLOR_EDGE := Color(0.922, 0.929, 0.914, 0.38)
const COLOR_TICK := Color(0.922, 0.929, 0.914, 0.9)
const COLOR_TICK_MINOR := Color(0.62, 0.65, 0.61, 0.55)
const COLOR_TICK_SUB := Color(0.62, 0.65, 0.61, 0.26)
const COLOR_LABEL := Color(0.922, 0.929, 0.914, 0.72)
const COLOR_ZERO := Color(0.851, 0.522, 0.549, 1.0)
const COLOR_UNIT := Color(0.62, 0.65, 0.61, 0.5)

## 数字用的字体（Theme/font_ui.tres）；留空时退回主题默认字体
@export var label_font: Font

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
	var font: Font = label_font if label_font != null else get_theme_default_font()
	var zoom := maxf(absf(xf.x.x), 0.0001)

	var step := float(STEPS[STEPS.size() - 1])
	for candidate in STEPS:
		if float(candidate) * zoom >= MIN_TICK_GAP:
			step = float(candidate)
			break
	var tick_px := step * zoom
	var label_step := step * LABEL_EVERY

	_draw_bands()

	var inv := xf.affine_inverse()
	var left := (inv * Vector2(0, 0)).x
	var right := (inv * Vector2(size.x, 0)).x
	var top := (inv * Vector2(0, 0)).y
	var bottom := (inv * Vector2(0, size.y)).y

	_draw_sub_ticks(xf, step, tick_px, left, right, top, bottom)

	# 上沿：世界 x
	var x := ceilf(left / step) * step
	while x <= right:
		var sx := (xf * Vector2(x, 0)).x
		if sx >= BAND:
			_draw_top_tick(font, sx, x, label_step)
		x += step

	# 左沿：世界 y
	var y := ceilf(top / step) * step
	while y <= bottom:
		var sy := (xf * Vector2(0, y)).y
		if sy >= BAND:
			_draw_left_tick(font, sy, y, label_step)
		y += step

	_draw_corner(font)


## 两条带子 + 内沿发丝线。三块矩形互不重叠，交角不会叠出更黑的方块。
func _draw_bands() -> void:
	var band := roundf(BAND)
	draw_rect(Rect2(band, 0, maxf(size.x - band, 0.0), band), COLOR_BG, true)
	draw_rect(Rect2(0, band, band, maxf(size.y - band, 0.0)), COLOR_BG, true)
	draw_rect(Rect2(0, 0, band, band), COLOR_BG, true)

	# 两条发丝线各走满全长：交角因此是一个独立的小方章
	var edge := TICK_BASE + 0.5
	draw_line(Vector2(0, edge), Vector2(size.x, edge), COLOR_EDGE, 1.0)
	draw_line(Vector2(edge, 0), Vector2(edge, size.y), COLOR_EDGE, 1.0)


## 大刻度之间再细分：间隔够宽时插 1 根（二分）或 4 根（五分）小刻度
func _draw_sub_ticks(xf: Transform2D, step: float, tick_px: float,
		left: float, right: float, top: float, bottom: float) -> void:
	var subdiv := 1
	if tick_px >= 120.0:
		subdiv = 5
	elif tick_px >= 62.0:
		subdiv = 2
	if subdiv <= 1:
		return

	var sub_step := step / float(subdiv)

	var nx := int(ceilf(left / sub_step))
	var nx_end := int(floorf(right / sub_step))
	while nx <= nx_end:
		if posmod(nx, subdiv) != 0:
			var sx := (xf * Vector2(nx * sub_step, 0)).x
			if sx >= BAND and sx <= size.x:
				var px := roundf(sx) + 0.5
				draw_line(Vector2(px, TICK_BASE - 3.0), Vector2(px, TICK_BASE), COLOR_TICK_SUB, 1.0)
		nx += 1

	var ny := int(ceilf(top / sub_step))
	var ny_end := int(floorf(bottom / sub_step))
	while ny <= ny_end:
		if posmod(ny, subdiv) != 0:
			var sy := (xf * Vector2(0, ny * sub_step)).y
			if sy >= BAND and sy <= size.y:
				var py := roundf(sy) + 0.5
				draw_line(Vector2(TICK_BASE - 3.0, py), Vector2(TICK_BASE, py), COLOR_TICK_SUB, 1.0)
		ny += 1


func _draw_top_tick(font: Font, sx: float, value: float, label_step: float) -> void:
	var zero := is_zero_approx(value)
	var labelled := zero or is_zero_approx(fmod(value, label_step))
	var x := roundf(sx) + 0.5

	if zero:
		# 零点用一块小色条，比单根线更容易扫到
		draw_rect(Rect2(x - 1.0, TICK_BASE - 11.0, 2.0, 11.0), COLOR_ZERO, true)
	elif labelled:
		draw_line(Vector2(x, TICK_BASE - 8.0), Vector2(x, TICK_BASE), COLOR_TICK, 1.0)
	else:
		draw_line(Vector2(x, TICK_BASE - 5.0), Vector2(x, TICK_BASE), COLOR_TICK_MINOR, 1.0)

	if not labelled:
		return

	var text := str(int(roundf(value)))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	# 贴右边的那根刻度，数字会跑出面板，只留刻度不写字
	if x + 3.0 + width > size.x - 1.0:
		return
	draw_string(font, Vector2(x + 3.0, 4.0 + font.get_ascent(FONT_SIZE)), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COLOR_ZERO if zero else COLOR_LABEL)


func _draw_left_tick(font: Font, sy: float, value: float, label_step: float) -> void:
	var zero := is_zero_approx(value)
	var labelled := zero or is_zero_approx(fmod(value, label_step))
	var y := roundf(sy) + 0.5

	if zero:
		draw_rect(Rect2(TICK_BASE - 11.0, y - 1.0, 11.0, 2.0), COLOR_ZERO, true)
	elif labelled:
		draw_line(Vector2(TICK_BASE - 8.0, y), Vector2(TICK_BASE, y), COLOR_TICK, 1.0)
	else:
		draw_line(Vector2(TICK_BASE - 5.0, y), Vector2(TICK_BASE, y), COLOR_TICK_MINOR, 1.0)

	if not labelled:
		return

	var text := str(int(roundf(value)))
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	# 数字以刻度线为中心上下排开；贴边的那根会跑出面板，只留刻度
	var start_y := y - text_width * 0.5
	if start_y < BAND + 2.0 or start_y + text_width > size.y - 2.0:
		return
	# 竖尺的数字转 90°，从刻度线往下读
	draw_set_transform(Vector2(3.0, start_y), PI / 2.0)
	draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			COLOR_ZERO if zero else COLOR_LABEL)
	draw_set_transform(Vector2.ZERO, 0.0)


## 交角的小方章：两条尺子的数字在这里交汇，写单位比写数字有用
func _draw_corner(font: Font) -> void:
	var band := roundf(BAND)
	var text := "px"
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UNIT_FONT_SIZE).x
	if width + 6.0 > band:
		return
	draw_string(font, Vector2((band - width) * 0.5, (band + font.get_ascent(UNIT_FONT_SIZE)) * 0.5 - 1.0),
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, UNIT_FONT_SIZE, COLOR_UNIT)
