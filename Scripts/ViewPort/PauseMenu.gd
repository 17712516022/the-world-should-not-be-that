class_name PauseMenu extends Control

## 子视口面板上的暂停菜单：点右上角「设置」把整棵树冻住，再决定接下来去哪。
##
## 里面能做四件事：返回游戏、重启当前关卡、回到标题、调总 / 音乐 / 音效音量。
## 暂停用 SceneTree.paused，本节点在场景里设成 PROCESS_MODE_ALWAYS，
## 所以冻住之后按钮和滑条照样响应；背景音乐不归场景树管，拖滑条能当场听见。
##
## 音量直接写 AudioManager 的三个属性（autoload 不随换场景重建），
## 回标题再开一局还是同一套值。

## 标题场景，和 TitleScreen.gd 的 GAME_SCENE 互为往返
const TITLE_SCENE := "res://Scene/Title/Title.tscn"
## 「设置」按钮所在的组（Scene/ViewPort/SubViewport.tscn 的 UI/SettingsButton）
const OPEN_BUTTON_GROUP := "pause_open_button"
## 关卡流程所在的组：Scene/ViewPort/SubViewport.tscn 的 SubViewport 挂着 LevelFlow.gd
const LEVEL_FLOW_GROUP := "level"

@onready var _master_slider: HSlider = %MasterSlider
@onready var _master_value: Label = %MasterValue
@onready var _music_slider: HSlider = %MusicSlider
@onready var _music_value: Label = %MusicValue
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _sfx_value: Label = %SfxValue
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _title_button: Button = %TitleButton


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var open_button := get_tree().get_first_node_in_group(OPEN_BUTTON_GROUP) as Button
	if open_button != null:
		open_button.pressed.connect(open)

	_setup_slider(_master_slider, _master_value, AudioManager.master_volume, _set_master)
	_setup_slider(_music_slider, _music_value, AudioManager.music_volume, _set_music)
	_setup_slider(_sfx_slider, _sfx_value, AudioManager.sfx_volume, _set_sfx)

	_resume_button.pressed.connect(_resume)
	_restart_button.pressed.connect(_restart_level)
	_title_button.pressed.connect(_back_to_title)
	for button in [_resume_button, _restart_button, _title_button]:
		button.mouse_entered.connect(_on_hover)


## 打开菜单并暂停。已经开着（连点）就什么都不做
func open() -> void:
	if visible:
		return
	AudioManager.play(AudioManager.Sound.UiClick, -8.0)
	_sync_sliders()
	visible = true
	get_tree().paused = true


func _resume() -> void:
	AudioManager.play(AudioManager.Sound.UiConfirm, -6.0)
	_close()


## 重启当前关：关卡节点换成同一关的新实例（代码区、碰撞体改动、角色位置全部回到开局）。
## 换关的溶解动画归 LevelFlow 管，这里只负责先把暂停解开、菜单收掉，
## 不然整棵树还冻着，溶解的 tween 不会往前走。
func _restart_level() -> void:
	AudioManager.play(AudioManager.Sound.UiConfirm, -6.0)
	var flow := get_tree().get_first_node_in_group(LEVEL_FLOW_GROUP)
	if flow == null or not flow.has_method("restart_level"):
		push_warning("PauseMenu：找不到 LevelFlow，重启关卡失败")
		return
	_close()
	flow.call("restart_level")


func _back_to_title() -> void:
	AudioManager.play(AudioManager.Sound.UiConfirm, -6.0)
	visible = false
	# 先解暂停再换场景：标题的节点是可暂停的，留着 paused 会整个定住
	get_tree().paused = false
	get_tree().change_scene_to_file(TITLE_SCENE)


## 关掉菜单、放开整棵树，把焦点还给子视口（留在界面上的话 A / D 会被吞）
func _close() -> void:
	visible = false
	get_tree().paused = false
	get_viewport().gui_release_focus()


## 场景被别的方式换掉（或者退出）时，别把整棵树留在暂停状态
func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false


func _setup_slider(slider: HSlider, value_label: Label, value: float, setter: Callable) -> void:
	slider.set_value_no_signal(value)
	_sync_label(value_label, slider.value)
	slider.value_changed.connect(_on_slider_changed.bind(value_label, setter))
	slider.drag_ended.connect(_on_drag_ended)


func _on_slider_changed(value: float, value_label: Label, setter: Callable) -> void:
	setter.call(value)
	_sync_label(value_label, value)


## 松手那一下补一声，顺便让玩家听见当前总音量 / 音效的档位
func _on_drag_ended(_value_changed: bool) -> void:
	AudioManager.play(AudioManager.Sound.UiClick, -12.0)


func _set_master(value: float) -> void:
	AudioManager.master_volume = value


func _set_music(value: float) -> void:
	AudioManager.music_volume = value


func _set_sfx(value: float) -> void:
	AudioManager.sfx_volume = value


## 每次打开都按 AudioManager 的当前值摆一遍，别处改过也不会显示错
func _sync_sliders() -> void:
	_master_slider.set_value_no_signal(AudioManager.master_volume)
	_music_slider.set_value_no_signal(AudioManager.music_volume)
	_sfx_slider.set_value_no_signal(AudioManager.sfx_volume)
	_sync_label(_master_value, _master_slider.value)
	_sync_label(_music_value, _music_slider.value)
	_sync_label(_sfx_value, _sfx_slider.value)


func _sync_label(value_label: Label, value: float) -> void:
	value_label.text = "%d%%" % roundi(value * 100.0)


func _on_hover() -> void:
	AudioManager.play(AudioManager.Sound.UiHover, -12.0)
