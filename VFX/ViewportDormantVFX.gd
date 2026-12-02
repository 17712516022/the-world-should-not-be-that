class_name ViewportDormantVFX extends Control

## 子视口失活 / 激活时的一层提示：先闪几下，再落到暗或亮。
##
## 「失活」= 焦点在 IDE 里，按键正在打代码，角色不动；这时子视口连闪几下后压暗，
## 和 IDE 那层「三个方块」的罩子正好是一对：一边亮着的才是能操作的。
## 「激活」= 焦点交回子视口（编译通过交棒、点「退出」、或者 IDE 被收起），
## 这时连闪几下再亮起来。
##
## 只画不吃鼠标（MOUSE_FILTER_IGNORE）：压暗的时候「退出」「显示碰撞」照样点得到。
##
## 挂在 Scene/ViewPort/SubViewport.tscn 里、UI 之后（最上层），所以连刻度尺和
## 三个按钮一起变暗——整块面板一起失活，不会只暗了画面一半。

## IDE 根节点所在的组（Scene/IDE/IDE.tscn）
const IDE_GROUP := "ide_window"

## 压暗用的颜色：和 IDE 的底色同一档，深藏青
const VEIL := Color(0.019608, 0.023529, 0.039216, 1.0)

## 闪的时候压到多暗（波峰）；失活后停在这个暗度，激活后停在 0（全亮）
const FLASH_ALPHA := 0.72
const DORMANT_ALPHA := 0.5
## 闪的时候的「谷」：失活时不要闪到全亮，留一点底暗，闪得像在抖而不是在闪白
const DORMANT_LOW := 0.08

## 每一闪的时长、闪完落到目标暗度的时长、闪几下
const BLINK_TIME := 0.06
const SETTLE_TIME := 0.14
const BLINKS := 4
## 开局先空几帧再定状态：CodeEdit 是延迟取焦的，第一帧还没拿到焦点，
## 照那一下判断会在开场白闪一次
const STARTUP_FRAMES := 3

var _alpha: float = 0.0
var _dormant: bool = false
var _frames: int = 0
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var dormant := _is_dormant()

	if _frames < STARTUP_FRAMES:
		_frames += 1
		# 等够帧数再直接落到该有的状态，不播闪
		if _frames == STARTUP_FRAMES:
			_dormant = dormant
			_set_alpha(DORMANT_ALPHA if dormant else 0.0)
		return

	if dormant == _dormant:
		return
	_dormant = dormant
	_play(DORMANT_ALPHA if dormant else 0.0)


## 焦点是不是在 IDE 里面（= 正在打代码，子视口失活）
func _is_dormant() -> bool:
	var ide := get_tree().get_first_node_in_group(IDE_GROUP) as Control
	if ide == null or not ide.is_visible_in_tree():
		return false
	var focused := get_viewport().gui_get_focus_owner()
	return focused != null and ide.is_ancestor_of(focused)


## 闪 BLINKS 下，然后落到 target（失活用一次，激活用一次）
func _play(target: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var low := DORMANT_LOW if target > 0.0 else 0.0
	_tween = create_tween()
	# 第一下从当前暗度抬到波峰，后面按波峰 / 波谷来回摆
	_tween.tween_method(_set_alpha, _alpha, FLASH_ALPHA, BLINK_TIME)
	for i in maxi(BLINKS - 1, 0):
		_tween.tween_method(_set_alpha, FLASH_ALPHA, low, BLINK_TIME)
		_tween.tween_method(_set_alpha, low, FLASH_ALPHA, BLINK_TIME)
	_tween.tween_method(_set_alpha, FLASH_ALPHA, target, SETTLE_TIME)


func _set_alpha(value: float) -> void:
	_alpha = clampf(value, 0.0, 1.0)
	# 全亮时不画：省掉一整层全屏半透明
	visible = _alpha > 0.001
	if visible:
		queue_redraw()


func _draw() -> void:
	if _alpha <= 0.001:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(VEIL.r, VEIL.g, VEIL.b, VEIL.a * _alpha), true)
