class_name IDEDormantVFX extends Control

## IDE 没被激活时盖在它上面的一层：整块压暗，中间三个大方块做波浪起伏。
##
## 「激活」看的是 GUI 焦点在不在 IDE 里面：写代码（CodeEdit 有焦点）、在侧栏搜索框
## 里打字都算激活；焦点交还给子视口之后（比如「编译」通过后交棒、或者点了「退出」）
## 才盖上这一层，一眼就能看出现在按键是给角色的。
##
## 编译结果（绿勾 / 红叉）还在屏幕上时不盖：那一下刚 release_focus，焦点已经走了，
## 罩子要是立刻压上去就把勾盖掉了。等结果完全淡出、再空一小段（HOLD_AFTER_RESULT）
## 才起，读起来是「勾收干净了，然后轮到三个点」。
##
## 只画不吃鼠标（MOUSE_FILTER_IGNORE）：点在层上照样落到下面的代码区，
## 点进代码区拿到焦点，这层就自己淡掉，不需要额外做「点击消失」。
##
## 由 IDE 根节点（Scripts/IDE/IDEWindow.gd）在 _ready 里 spawn 成最后一个子节点，
## 所以压在窗框上面。IDE 收起、或者正在播 CRT 收放动画时都不显示：
## 那两个状态下不该再提示「未激活」。

## CompileVFX 所在的组（VFX/CompileVFX.gd 自己加进去）
const COMPILE_VFX_GROUP := "compile_vfx"

## 压暗整块 IDE 的罩子；留一点透明度，让底下的窗框还看得见轮廓
const VEIL := Color(0.019608, 0.023529, 0.039216, 0.82)
## 方块的颜色：奶油白，和编辑器里的文字同一档
const BLOCK_COLOR := Color(0.921569, 0.929412, 0.913725, 1.0)

## 波浪：相位速度（弧度 / 秒）、三个方块之间错开的相位、起伏高度占半边长的比例
const WAVE_SPEED := 3.4
const PHASE_GAP := 0.85
const WAVE_RATIO := 0.85
## 波谷里的方块压到多暗（波峰是 1.0）
const BLOCK_DIM := 0.62

## 方块半边长按 IDE 短边算，再卡在这个区间里；方块间距 = 半边长 × 这个倍数
const BLOCK_HALF_RATIO := 0.058
const BLOCK_HALF_MIN := 14.0
const BLOCK_HALF_MAX := 30.0
const BLOCK_GAP_RATIO := 3.1

## 淡入淡出的时长，以及编译结果收干净之后还要空多久才起（秒）
const FADE_TIME := 0.16
const HOLD_AFTER_RESULT := 0.14

var _time: float = 0.0
var _alpha: float = 0.0
## 编译结果刚收完还要等的秒数
var _rest: float = 0.0


## 挂到 IDE 根节点上；已经有了就返回原来那层
static func spawn(host: Control) -> IDEDormantVFX:
	if host == null:
		return null
	var existing := host.get_node_or_null("IDEDormantVFX") as IDEDormantVFX
	if existing != null:
		return existing

	var fx := IDEDormantVFX.new()
	fx.name = "IDEDormantVFX"
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.visible = false
	host.add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return fx


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _is_result_playing():
		# 勾 / 叉还在（含淡出）：一直重置计时，等它彻底收掉才允许起
		_rest = HOLD_AFTER_RESULT
	elif _rest > 0.0:
		_rest = maxf(_rest - delta, 0.0)

	var target := 1.0 if _rest <= 0.0 and _is_dormant() else 0.0
	_alpha = move_toward(_alpha, target, delta / FADE_TIME)
	# 淡出到看不见就停手：不再占一帧的 queue_redraw
	visible = _alpha > 0.001
	if not visible:
		return
	_time += delta
	queue_redraw()


## 编译结果（绿勾 / 红叉）还在屏幕上
func _is_result_playing() -> bool:
	for node in get_tree().get_nodes_in_group(COMPILE_VFX_GROUP):
		var fx := node as CompileVFX
		if fx != null and fx.is_showing_result():
			return true
	return false


## IDE 在屏幕上、没在播收放动画，而且焦点不在 IDE 里面（= 按键正给角色）
func _is_dormant() -> bool:
	var ide := get_parent() as Control
	if ide == null or not ide.is_visible_in_tree():
		return false
	if ide.has_method("is_animating") and ide.is_animating():
		return false

	var focused := get_viewport().gui_get_focus_owner()
	return focused == null or not ide.is_ancestor_of(focused)


func _draw() -> void:
	var alpha := clampf(_alpha, 0.0, 1.0)
	if alpha <= 0.0 or size.x < 1.0:
		return

	draw_rect(Rect2(Vector2.ZERO, size), Color(VEIL.r, VEIL.g, VEIL.b, VEIL.a * alpha), true)

	var half := clampf(minf(size.x, size.y) * BLOCK_HALF_RATIO, BLOCK_HALF_MIN, BLOCK_HALF_MAX)
	var gap := half * BLOCK_GAP_RATIO
	var center := size * 0.5

	for i in 3:
		# 三个方块错开相位，同一条正弦从头跑到尾，看起来就是一道横着走的波
		var lift := sin(_time * WAVE_SPEED - float(i) * PHASE_GAP)
		var middle := Vector2(
				center.x + (float(i) - 1.0) * gap,
				center.y - lift * half * WAVE_RATIO)
		# 落在整像素上：方块边缘斜着压在半个像素之间会糊成灰边
		var box := Rect2(
				Vector2(roundf(middle.x - half), roundf(middle.y - half)),
				Vector2(half, half) * 2.0)
		var tint := Color(BLOCK_COLOR.r, BLOCK_COLOR.g, BLOCK_COLOR.b,
				BLOCK_COLOR.a * alpha * lerpf(BLOCK_DIM, 1.0, (lift + 1.0) * 0.5))
		# 先垫一圈近黑的边，深色罩子上边缘才不糊
		draw_rect(box.grow(2.0), Color(0.02, 0.02, 0.03, alpha), true)
		draw_rect(box, tint, true)
