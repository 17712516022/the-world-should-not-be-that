class_name IDEWindow extends Control

## IDE 窗口本体：标题栏的 × 把它收起来，子视口顺势铺满整块画面。
##
## 收放是一段 CRT 关机的过场：整块 IDE 纵向压成一条亮线、提亮、熄掉，
## 子视口在这段时间里向左铺满；打开时反过来——视口让出位置，IDE 从一条线亮起来。
## 压线是 scale.y 加 pivot 居中，提亮是 modulate 拉到 1 以上（1-bit 界面里没有
## 更白的颜色可用，靠超亮才闪得出来）。
##
## 动画期间把 z_index 抬到子视口之上：兄弟节点里子视口画在 IDE 后面，
## 不抬的话压线那一下会被迎面滑来的游戏画面挡掉一半；动画结束再放回原层级。
##
## 收起只动两样东西：自己的 scale / modulate，和子视口（组 viewport_panel）左右两边的 offset。
## 分栏像素不在这里写死——_ready 时把场景里摆好的值记下来，放回时原样还回去，
## 窗口宽窄变了也不会把 IDE 和子视口叠在一起。
##
## 「打开 IDE」按钮由子视口左上角那一个负责（组 ide_open_button），
## 收起时淡入、放回时立刻消失，按一下调 open()。

## 子视口的组名（Scene/ViewPort/SubViewport.tscn 的根节点）
const VIEWPORT_GROUP := "viewport_panel"
## 收起后浮在子视口左上角的「打开 IDE」按钮
const OPEN_BUTTON_GROUP := "ide_open_button"
## 标题栏右侧的关闭按钮
const CLOSE_PATH := "Frame/Layout/TitleBar/Margin/Row/WinClose"
## 悬停时给关闭按钮染一层暖红，让「这里真的能点」看得出来
const CLOSE_HOVER_TINT := Color(1.0, 0.84, 0.84)
## 动画期间 IDE 要压在子视口上面
const RAISED_Z := 10

## 压成线用的纵向缩放。别用 0：0 会让节点整个消失，留一丝才看得见那条亮线
const LINE_SCALE := 0.015
## 压线 / 熄线 / 子视口铺开 / 开机展开 的时长（秒）
const COLLAPSE_TIME := 0.12
const LINE_FADE_TIME := 0.06
const FILL_TIME := 0.20
const BOOT_TIME := 0.16
## 关机时那条线、开机时那下闪光的颜色（>1 的亮度靠 modulate 提亮）
const LINE_TINT := Color(2.0, 1.85, 1.8)
## 「打开 IDE」按钮淡入的时长
const BUTTON_FADE_TIME := 0.12

var _viewport: Control
var _close_button: Control
## 场景里摆好的左右分栏，放回时照原样还回去
var _split_left: float = 0.0
var _split_right: float = 0.0
var _split_cached: bool = false
## 场景里摆好的层级与鼠标过滤，动画结束要还原
var _base_z: int = 0
var _base_mouse_filter: int = Control.MOUSE_FILTER_STOP
## 同一时间只跑一段收放，连点不会把两段 tween 叠在一起
var _animating: bool = false
var _button_tween: Tween


func _ready() -> void:
	add_to_group("ide_window")
	_base_z = z_index
	_base_mouse_filter = mouse_filter
	_ensure_viewport()
	_setup_close_button()
	_set_open_buttons_visible(false)
	# 焦点不在 IDE 里时盖一层「三个点」的罩子（VFX/IDEDormantVFX.gd）
	IDEDormantVFX.spawn(self)


## 记下场景里摆好的分栏；子视口晚进树时也能补上
func _ensure_viewport() -> void:
	if not is_instance_valid(_viewport):
		_viewport = get_tree().get_first_node_in_group(VIEWPORT_GROUP) as Control
	if _viewport == null or _split_cached:
		return
	_split_left = _viewport.offset_left
	_split_right = _viewport.offset_right
	_split_cached = true


func is_open() -> bool:
	return visible


## 正在播 CRT 收放动画。这期间不该再提示「未激活」，罩子会自己躲开
func is_animating() -> bool:
	return _animating


## 标题栏的 ×：IDE 关机（压成一条线熄掉），子视口铺满整块画面
func close() -> void:
	if not visible or _animating:
		return
	_animating = true
	_begin_animation()
	_ensure_viewport()

	var crt := create_tween()
	var collapse := crt.tween_property(self, "scale:y", LINE_SCALE, COLLAPSE_TIME)
	collapse.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	crt.parallel().tween_property(self, "modulate", LINE_TINT, COLLAPSE_TIME)
	crt.tween_property(self, "modulate:a", 0.0, LINE_FADE_TIME)

	var fill := _tween_viewport(0.0, 0.0, FILL_TIME)

	await crt.finished
	if not is_instance_valid(self):
		return

	visible = false
	_end_animation()
	# 藏起来之后才交还焦点：压线那一下按键还该落在编辑器里
	get_viewport().gui_release_focus()
	_set_open_buttons_visible(true)

	if fill != null and fill.is_running():
		await fill.finished
	_animating = false


## 「打开 IDE」按钮调这里：视口让出分栏的位置，IDE 从一条线亮起来
func open() -> void:
	if visible or _animating:
		return
	_animating = true
	_set_open_buttons_visible(false)
	# 先摆成关机后的样子：一条看不见的亮线，由 tween 从黑亮到白。
	# 先亮出节点再取 pivot：藏着的这段时间窗口可能被改过大小，尺寸要以现在为准
	visible = true
	scale.y = LINE_SCALE
	modulate = Color(LINE_TINT.r, LINE_TINT.g, LINE_TINT.b, 0.0)
	_begin_animation()

	var crt := create_tween()
	crt.tween_property(self, "modulate:a", 1.0, LINE_FADE_TIME)
	var boot := crt.tween_property(self, "scale:y", 1.0, BOOT_TIME)
	boot.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	crt.parallel().tween_property(self, "modulate", Color.WHITE, BOOT_TIME)

	var restore := _tween_viewport(_split_left, _split_right, FILL_TIME)

	await crt.finished
	if not is_instance_valid(self):
		return
	_end_animation()

	if restore != null and restore.is_running():
		await restore.finished

	# 先交焦点再撤动画标记：否则「未激活」那层会先盖上、再收笔
	var editor := get_tree().get_first_node_in_group("code_editor") as CodeEditor
	if editor != null and editor.is_visible_in_tree():
		editor.grab_focus()
	_animating = false


## 子视口左右两边滑到指定位置；同一条 tween 管两边，边缘不会走散
func _tween_viewport(left: float, right: float, duration: float) -> Tween:
	if _viewport == null:
		return null
	var tw := create_tween()
	tw.set_parallel(true)
	var slide := tw.tween_property(_viewport, "offset_left", left, duration)
	slide.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_viewport, "offset_right", right, duration)
	return tw


## 动画前的准备：绕中心压线、抬到子视口上面、动画期间不吃点击
func _begin_animation() -> void:
	pivot_offset = size * 0.5
	z_index = RAISED_Z
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 动画后的收尾：层级 / 缩放 / 亮度 / 鼠标过滤全部还原成场景里的样子
func _end_animation() -> void:
	scale = Vector2.ONE
	modulate = Color.WHITE
	z_index = _base_z
	mouse_filter = _base_mouse_filter


## 「打开 IDE」按钮：收起后淡入，放回时立刻消失（别让它跟着动画一起飘）
func _set_open_buttons_visible(shown: bool) -> void:
	if _button_tween != null and _button_tween.is_valid():
		_button_tween.kill()

	var buttons: Array[CanvasItem] = []
	for node in get_tree().get_nodes_in_group(OPEN_BUTTON_GROUP):
		var button := node as CanvasItem
		if button != null:
			buttons.append(button)

	if not shown:
		for button in buttons:
			button.visible = false
			button.modulate.a = 1.0
		return

	if buttons.is_empty():
		return
	_button_tween = create_tween()
	_button_tween.set_parallel(true)
	for button in buttons:
		button.visible = true
		button.modulate.a = 0.0
		_button_tween.tween_property(button, "modulate:a", 1.0, BUTTON_FADE_TIME)


func _setup_close_button() -> void:
	_close_button = get_node_or_null(CLOSE_PATH) as Control
	if _close_button == null:
		return
	_close_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_button.mouse_entered.connect(_on_close_hover.bind(true))
	_close_button.mouse_exited.connect(_on_close_hover.bind(false))
	_close_button.gui_input.connect(_on_close_gui_input)


func _on_close_hover(hovered: bool) -> void:
	if _close_button != null:
		_close_button.modulate = CLOSE_HOVER_TINT if hovered else Color.WHITE


func _on_close_gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse == null or not mouse.pressed or mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	AudioManager.play(AudioManager.Sound.UiClick, -8.0)
	close()
