class_name CollisionToggle extends CheckButton

## 可用时的文字；冷却中显示「显示碰撞 8s」
const LABEL_READY := "显示碰撞"
const LABEL_COOLING := "显示碰撞 %ds"

## 点亮那一声（探针扫开）；熄灭那一声在 VFX/CollisionPeekVFX.gd 里
const SOUND_PEEK := AudioManager.Sound.CollisionPeek
const SOUND_PEEK_DB := -11.0

## 上一次写进按钮的秒数：数字变了才改文字，免得每帧都让按钮重排
var _shown_secs: int = -1


func _ready() -> void:
	# 和退出按钮一样不抢焦点：点完还能直接用 A / D 控制角色
	focus_mode = Control.FOCUS_NONE
	button_pressed = EventBus.collision_display_visible
	toggled.connect(_on_toggled)
	# 探针到点熄灭、冷却开始 / 走完、换关复位，按钮都跟着走
	EventBus.collision_display_changed.connect(_on_display_changed)
	EventBus.peek_cooldown_changed.connect(_on_cooldown_changed)
	# 平时不跑 _process，只有冷却中才逐帧刷倒计时
	set_process(false)
	_on_cooldown_changed(EventBus.peek_cooldown_left)


func _process(_delta : float) -> void:
	# 冷却中逐秒刷新；秒数没变就什么都不做
	var secs := ceili(EventBus.peek_cooldown_left)
	if secs == _shown_secs:
		return
	_shown_secs = secs
	text = LABEL_COOLING % secs


func _on_toggled(pressed : bool) -> void:
	# 只有「按下」才有意义；弹起是探针结束或程序复位，不做事
	if not pressed:
		return

	# 先回弹，真实状态交给 EventBus 决定：成功了再按下去，冷却中 / 正在亮着就保持弹起
	set_pressed_no_signal(false)
	if not EventBus.use_peek():
		AudioManager.play(AudioManager.Sound.UiClick, -16.0)
		return

	# 点亮的声音交给闪光那一声，按钮只留一记很轻的点击垫底
	AudioManager.play(AudioManager.Sound.UiClick, -20.0)
	AudioManager.play(SOUND_PEEK, SOUND_PEEK_DB)
	set_pressed_no_signal(true)


## 探针亮 / 灭：只同步按钮外观，不走 toggled，所以不会补一声提示音
func _on_display_changed(visible_now : bool) -> void:
	if button_pressed != visible_now:
		set_pressed_no_signal(visible_now)


## 冷却开始 / 结束：换文字、置灰、按需跑倒计时
func _on_cooldown_changed(left : float) -> void:
	if left > 0.0:
		_shown_secs = ceili(left)
		text = LABEL_COOLING % _shown_secs
		disabled = true
		set_process(true)
	else:
		_shown_secs = 0
		text = LABEL_READY
		disabled = false
		set_process(false)
