class_name CompileVFX
extends Control

## 点「编译」之后的一小段过场。
##
## 流程固定：先把代码区从头到尾扫一遍，扫完再按结果收尾。
##   有错   → 屏幕震动 + 暗红闪一下 + 一个大红叉，状态栏连闪三下
##   通过   → 绿色辉光从代码区扩散出去 + 一个绿勾，状态栏亮一下
##
## 整层盖在编辑器所在的最外层 Control 上，只画、不吃鼠标。
## 震动是把最外层 Control 的 position 抖开再放回去，所以连子视口里的画面一起晃。

signal scan_finished

const SCAN_SHADER: Shader = preload("res://VFX/scan_fx.gdshader")
const FLASH_SHADER: Shader = preload("res://VFX/flash_fx.gdshader")

## 和 IDE 同一套 1-bit 调色板；绿勾用的是关卡里草地那档绿
const COLOR_SCAN := Color(0.922, 0.929, 0.914, 1.0)
const COLOR_ERROR := Color(0.902, 0.243, 0.267, 1.0)
const COLOR_SUCCESS := Color(0.478, 0.831, 0.494, 1.0)

## 红叉 / 绿勾占代码区短边的比例，以及上下限
const MARK_SCALE := 0.62
const MARK_MIN := 96.0
const MARK_MAX := 300.0

var _editor: Control

var _scan: ColorRect
var _tint: ColorRect
var _flash: ColorRect
var _mark_layer: Control

## 0 = 不画，1 = 红叉，2 = 绿勾
var _mark_kind: int = 0
var _mark_progress: float = 0.0
var _mark_alpha: float = 0.0

## 震动作用在最外层 Control 上，记下它原来的位置好还原
var _shake_target: Control
var _shake_origin := Vector2.ZERO
var _shake_time: float = 0.0
var _shake_duration: float = 0.0
var _shake_amplitude: float = 0.0


## 红叉 / 绿勾画在最上面的一个小图层里，免得被下面的闪屏盖住
## （fx 故意不写类型：内嵌类里再引用外面的 class_name 容易踩循环解析）
class MarkLayer extends Control:
	var fx

	func _draw() -> void:
		if fx != null:
			fx.paint_mark(self)


## 在编辑器所在的窗口里挂一层；已经有了就返回原来那层
static func spawn(editor: Control) -> CompileVFX:
	if editor == null:
		return null
	var host := top_control(editor)
	if host == null:
		return null

	var existing := host.get_node_or_null("CompileVFX") as CompileVFX
	if existing != null:
		return existing

	var fx := CompileVFX.new()
	fx.name = "CompileVFX"
	fx._editor = editor
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return fx


## 从编辑器往上找最外层的 Control：主场景里是 Test，单跑 IDE 时是 IDE 自己
static func top_control(node: Node) -> Control:
	var current := node
	while current != null and current.get_parent() is Control:
		current = current.get_parent()
	return current as Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	_build_layers()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 别的层（比如 VFX/IDEDormantVFX.gd 的未激活罩子）靠这个组打听「结果还在播吗」
	add_to_group("compile_vfx")
	# 换分辨率时叉 / 勾的位置跟着代码区走
	resized.connect(_on_resized)


## 红叉 / 绿勾还在屏幕上（含淡出那一段）。false 表示结果已经收干净、可以盖别的东西了
func is_showing_result() -> bool:
	return _mark_kind != 0


func _on_resized() -> void:
	if _mark_layer != null:
		_mark_layer.queue_redraw()


func _build_layers() -> void:
	_scan = ColorRect.new()
	_scan.name = "Scan"
	_scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scan.visible = false
	var scan_mat := ShaderMaterial.new()
	scan_mat.shader = SCAN_SHADER
	_scan.material = scan_mat
	add_child(_scan)

	_tint = ColorRect.new()
	_tint.name = "Tint"
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.color = Color(0, 0, 0, 0)
	add_child(_tint)
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flash_mat := ShaderMaterial.new()
	flash_mat.shader = FLASH_SHADER
	_flash.material = flash_mat
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_mark_layer = MarkLayer.new()
	_mark_layer.name = "Mark"
	_mark_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_mark_layer as MarkLayer).fx = self
	add_child(_mark_layer)
	_mark_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


#region 对外接口

## 扫一遍代码区，扫完把 scan_finished 发出去（也可以直接 await 这个函数）
func play_scan(travel: float = 0.5) -> void:
	if not is_inside_tree() or _editor == null or not is_instance_valid(_editor):
		scan_finished.emit()
		return

	# 等一帧，编辑器刚拿到焦点 / 布局刚变时 size 才是准的
	await get_tree().process_frame
	if not is_instance_valid(self):
		return

	var rect := code_rect()
	_scan.position = rect.position
	_scan.size = rect.size
	_scan.visible = true

	var mat := _scan.material as ShaderMaterial
	mat.set_shader_parameter("sweep_color", COLOR_SCAN)
	mat.set_shader_parameter("intensity", 1.0)
	mat.set_shader_parameter("progress", 0.0)

	var front := create_tween()
	front.tween_method(_set_scan_progress.bind(mat), 0.0, 1.0, travel)
	front.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await front.finished
	if not is_instance_valid(self):
		return

	# 扫完让身后那层余辉自己淡掉，不要咔一下消失
	var fade := create_tween()
	fade.tween_method(_set_scan_intensity.bind(mat), 1.0, 0.0, 0.16)
	await fade.finished
	if not is_instance_valid(self):
		return

	_scan.visible = false
	scan_finished.emit()


## 编译失败：震动 + 闪红 + 大红叉，状态栏连闪
func play_error() -> void:
	set_mark(1)
	_flash_screen(COLOR_ERROR, 0.5, 0.22)
	pulse_status(3)
	shake(8.0, 0.34)

	# 先让闪屏和震动起头，叉再压上来
	await get_tree().create_timer(0.06).timeout
	if not is_instance_valid(self):
		return

	var draw_in := create_tween()
	draw_in.tween_method(_set_mark_progress, 0.0, 1.0, 0.24)
	draw_in.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await draw_in.finished
	if not is_instance_valid(self):
		return

	await get_tree().create_timer(0.55).timeout
	if not is_instance_valid(self):
		return

	var fade := create_tween()
	fade.tween_method(_set_mark_alpha, 1.0, 0.0, 0.26)
	await fade.finished
	if not is_instance_valid(self):
		return
	set_mark(0)


## 编译通过：绿色辉光扩散，光铺开之后绿勾再落下来
func play_success() -> void:
	set_mark(2)
	_flash_screen(COLOR_SUCCESS, 0.85, 0.55)
	pulse_status(1)

	await get_tree().create_timer(0.12).timeout
	if not is_instance_valid(self):
		return

	var draw_in := create_tween()
	draw_in.tween_method(_set_mark_progress, 0.0, 1.0, 0.3)
	draw_in.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await draw_in.finished
	if not is_instance_valid(self):
		return

	await get_tree().create_timer(0.6).timeout
	if not is_instance_valid(self):
		return

	var fade := create_tween()
	fade.tween_method(_set_mark_alpha, 1.0, 0.0, 0.24)
	await fade.finished
	if not is_instance_valid(self):
		return
	set_mark(0)


## 状态栏闪几下：失败闪三次（红色偏亮），成功亮一下
func pulse_status(times: int, color: Color = Color(1.9, 1.9, 1.9, 1.0)) -> void:
	var status := find_status_bar()
	if status == null:
		return
	var tw := create_tween()
	for i in maxi(times, 1):
		tw.tween_property(status, "modulate", color, 0.06)
		tw.tween_property(status, "modulate", Color(1, 1, 1, 1), 0.07)


## 屏幕震动：把最外层 Control 抖开再放回去
func shake(amplitude: float, duration: float) -> void:
	var target := top_control(_editor)
	if target == null:
		return
	_shake_target = target
	_shake_origin = target.position
	_shake_duration = maxf(duration, 0.02)
	_shake_time = _shake_duration
	_shake_amplitude = amplitude
	set_process(true)

#endregion


#region 逐帧与绘制

func _process(delta: float) -> void:
	if _shake_time <= 0.0:
		set_process(false)
		return
	if not is_instance_valid(_shake_target):
		set_process(false)
		return

	_shake_time -= delta
	if _shake_time <= 0.0:
		_shake_target.position = _shake_origin
		set_process(false)
		return

	# 平方衰减：开头最猛，末尾刚好停住
	var decay := _shake_time / _shake_duration
	var amp := _shake_amplitude * decay * decay
	_shake_target.position = _shake_origin + Vector2(
			randf_range(-amp, amp), randf_range(-amp, amp))


## 红叉 / 绿勾。坐标全部按代码区算，所以缩放窗口后还是压在代码正中间。
func paint_mark(ci: CanvasItem) -> void:
	if _mark_kind == 0 or _mark_alpha <= 0.001:
		return

	var rect := code_rect()
	var center := rect.position + rect.size * 0.5
	var box := clampf(minf(rect.size.x, rect.size.y) * MARK_SCALE, MARK_MIN, MARK_MAX)
	var half := box * 0.5
	var width := maxf(box * 0.115, 7.0)
	var tint := COLOR_ERROR if _mark_kind == 1 else COLOR_SUCCESS
	var progress := clampf(_mark_progress, 0.0, 1.0)

	# 背后一团同色氛围光，让叉 / 勾不像是硬贴上去的（三层同心圆凑出柔边）
	for i in 3:
		var t := float(i) / 3.0
		var radius := box * (0.95 - 0.18 * t)
		ci.draw_circle(center, radius, Color(tint.r, tint.g, tint.b, 0.05 * _mark_alpha))

	if _mark_kind == 1:
		var a := center + Vector2(-half, -half)
		var b := center + Vector2(half, half)
		var c := center + Vector2(half, -half)
		var d := center + Vector2(-half, half)
		_stroke(ci, a, b, clampf(progress / 0.55, 0.0, 1.0), width, tint)
		_stroke(ci, c, d, clampf((progress - 0.45) / 0.55, 0.0, 1.0), width, tint)
	else:
		var a := center + Vector2(-half * 0.78, half * 0.05)
		var b := center + Vector2(-half * 0.2, half * 0.62)
		var c := center + Vector2(half * 0.84, -half * 0.62)
		_stroke(ci, a, b, clampf(progress / 0.42, 0.0, 1.0), width, tint)
		_stroke(ci, b, c, clampf((progress - 0.38) / 0.62, 0.0, 1.0), width, tint)


## 一笔：先铺一层近黑的描边，再压上颜色，边缘才不会糊在深色底上
func _stroke(ci: CanvasItem, from: Vector2, to: Vector2, amount: float, width: float, color: Color) -> void:
	if amount <= 0.0:
		return
	var end := from.lerp(to, amount)
	var alpha := _mark_alpha
	ci.draw_line(from, end, Color(0.02, 0.02, 0.03, 0.85 * alpha), width + 6.0)
	ci.draw_line(from, end, Color(color.r, color.g, color.b, alpha), width)

#endregion


#region 内部小工具

func set_mark(kind: int) -> void:
	_mark_kind = kind
	_mark_progress = 0.0
	_mark_alpha = 1.0 if kind != 0 else 0.0
	_mark_layer.queue_redraw()


func _set_mark_progress(value: float) -> void:
	_mark_progress = value
	_mark_layer.queue_redraw()


func _set_mark_alpha(value: float) -> void:
	_mark_alpha = value
	_mark_layer.queue_redraw()


func _set_scan_progress(value: float, mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("progress", value)


func _set_scan_intensity(value: float, mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("intensity", value)


## 闪屏：成功是往外扩的绿环，失败是原地一记暗红
func _flash_screen(color: Color, peak: float, duration: float) -> void:
	var mat := _flash.material as ShaderMaterial
	var center := code_rect().get_center()
	mat.set_shader_parameter("glow_color", color)
	mat.set_shader_parameter("center", Vector2(center.x / maxf(size.x, 1.0), center.y / maxf(size.y, 1.0)))
	mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	mat.set_shader_parameter("intensity", 0.0)

	var success := color == COLOR_SUCCESS
	var from_radius := 0.0
	var to_radius := 0.9 if success else 0.18
	mat.set_shader_parameter("ring_radius", from_radius)
	mat.set_shader_parameter("core_strength", 0.25 if success else 0.45)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_method(_set_flash_intensity.bind(mat), peak, 0.0, duration).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_flash_radius.bind(mat), from_radius, to_radius, duration).set_ease(Tween.EASE_OUT)

	# 整屏染色比光斑更抓眼，失败红一下、成功绿一下
	var tint := Color(color.r, color.g, color.b, 0.16 if success else 0.2)
	var tint_tw := create_tween()
	tint_tw.tween_property(_tint, "color", tint, 0.06)
	tint_tw.tween_property(_tint, "color", Color(color.r, color.g, color.b, 0.0), duration)


func _set_flash_intensity(value: float, mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("intensity", value)


func _set_flash_radius(value: float, mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("ring_radius", value)


## 代码区在 VFX 层里的矩形（两个 Control 都没有旋转缩放，直接减就够准）
func code_rect() -> Rect2:
	if _editor == null or not is_instance_valid(_editor):
		return Rect2(Vector2.ZERO, size)
	var rect := _editor.get_global_rect()
	var origin := get_global_rect().position
	return Rect2(rect.position - origin, rect.size)


func find_status_bar() -> Control:
	var host := top_control(_editor)
	if host == null:
		return null
	return host.find_child("StatusBar", true, false) as Control

#endregion
