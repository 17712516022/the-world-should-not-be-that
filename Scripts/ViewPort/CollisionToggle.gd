class_name CollisionToggle extends CheckButton

## 子视口左上角的「显示碰撞」按钮，也是玩家唯一能看碰撞的地方。
##
## 它不是开关，是「探针」：点一下用掉一次，本关所有碰撞体亮 PEEK_DURATION（4 秒）后
## 自己熄灭；每关 3 次，进关 / 重启关卡时补满，按钮上写着还剩几次。
##
## 为什么要限次：这游戏的核心是「看到的和真正能站的不是一回事」，一个免费的全图透视
## 等于把答案贴在题目上。有次数、有时长，才留得住「试出来」的乐趣。
##
## 想看某个具体物件时不消耗次数：在 IDE 侧边栏点中它，那个碰撞体就一直显示着
## （EventBus.inspect_target，由 CollisionList 设置）。
##
## 状态全在 EventBus 里，按钮只负责触发和跟随：
##   - 点一下 → EventBus.use_peek()，成功就按下，没次数就保持弹起；
##   - 探针到点熄灭 → collision_display_changed(false)，按钮跟着弹起来。

## 文字模板：显示碰撞 ×剩余次数
const LABEL_FORMAT := "显示碰撞 ×%d"

## 点亮那一声（探针扫开）；熄灭那一声在 VFX/CollisionPeekVFX.gd 里
const SOUND_PEEK := AudioManager.Sound.CollisionPeek
const SOUND_PEEK_DB := -11.0

func _ready() -> void:
	# 和退出按钮一样不抢焦点：点完还能直接用 A / D 控制角色
	focus_mode = Control.FOCUS_NONE
	button_pressed = EventBus.collision_display_visible
	toggled.connect(_on_toggled)
	# 探针到点熄灭、换关复位，按钮都跟着走
	EventBus.collision_display_changed.connect(_on_display_changed)
	EventBus.peek_charges_changed.connect(_on_charges_changed)
	_refresh_label()

func _on_toggled(pressed: bool) -> void:
	# 只有「按下」才有意义；弹起是探针结束或程序复位，不做事
	if not pressed:
		return

	# 先回弹，真实状态交给 EventBus 决定：成功了再按下去，没次数就保持弹起
	set_pressed_no_signal(false)
	if not EventBus.use_peek():
		AudioManager.play(AudioManager.Sound.UiClick, -16.0)
		_update_tooltip()
		return

	# 点亮的声音交给闪光那一声，按钮只留一记很轻的点击垫底
	AudioManager.play(AudioManager.Sound.UiClick, -20.0)
	AudioManager.play(SOUND_PEEK, SOUND_PEEK_DB)
	set_pressed_no_signal(true)

## 探针亮 / 灭：只同步按钮外观，不走 toggled，所以不会补一声提示音
func _on_display_changed(visible_now: bool) -> void:
	if button_pressed != visible_now:
		set_pressed_no_signal(visible_now)

func _on_charges_changed(charges: int, _max_charges: int) -> void:
	_refresh_label()
	# 次数用完就点不动了，省得玩家对着一个按不响的按钮反复点
	disabled = charges <= 0

func _refresh_label() -> void:
	text = LABEL_FORMAT % EventBus.peek_charges
	_update_tooltip()

func _update_tooltip() -> void:
	if EventBus.peek_charges <= 0:
		tooltip_text = "本关的探针用完了（每关 %d 次）。想看清某个物件就在左边侧栏点它。" % EventBus.peek_charges_max
	else:
		tooltip_text = "亮出全关碰撞体 %d 秒，本关还剩 %d 次" % [
			int(EventBus.PEEK_DURATION), EventBus.peek_charges,
		]
