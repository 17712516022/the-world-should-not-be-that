class_name LevelTitleVFX extends Control

## 进入关卡时在子视口中央浮出的关卡名。
##
## 由 LevelFlow 在每次进关时点名：开始游戏 / 继续游戏 / 关卡选择 / 通关进下一关 / 重开关卡，
## 全都走 _announce()，所以名字出现的地方只有一个。
##
## 节奏：很快浮出来 → 停一拍 → 慢慢淡掉并往上飘一点。
## 只画不吃鼠标，游戏照常能操作。
##
## 从标题进关时底下还压着 VFX/EntryTransition 的黑场 / 雪花，
## LevelFlow 会等它收尾再叫这里浮名字，免得名字在雪花里闪一下。

## 浮出 / 停留 / 淡出（秒）。淡出比浮出慢一截，收尾才像「慢慢消失」
const FADE_IN := 0.22
const HOLD := 1.5
const FADE_OUT := 1.15
## 浮出时从下方多少像素升上来，淡出时再往上飘同样的距离
const RISE := 12.0

@onready var stack: VBoxContainer = $Stack
@onready var caption: Label = $Stack/Caption
@onready var title_label: Label = $Stack/Title

var _tween: Tween
## Stack 的静止位置：出场从下方 RISE 处浮回这里
var _stack_y := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	modulate.a = 0.0
	_stack_y = stack.position.y


## 报出第 index / total 关的名字。重复调用会掐掉上一段，从这一段的开头重新浮
func show_title(title: String, index: int, total: int) -> void:
	if not is_inside_tree():
		return

	title_label.text = title
	caption.text = "第 %d / %d 关" % [index, total]

	_kill_tween()
	stack.position.y = _stack_y + RISE
	modulate.a = 0.0
	visible = true

	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, FADE_IN)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(stack, "position:y", _stack_y, FADE_IN)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(HOLD)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(stack, "position:y", _stack_y - RISE, FADE_OUT)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_on_faded)


## 马上收起来：换关的溶解要开始了，别让上一关的名字压在溶解层上面
func hide_now() -> void:
	_kill_tween()
	visible = false
	modulate.a = 0.0
	stack.position.y = _stack_y


func _on_faded() -> void:
	visible = false
	stack.position.y = _stack_y


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
