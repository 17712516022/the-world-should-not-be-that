class_name EntryTransition extends Control

## 从标题进入关卡时的「落地」过场。
##
## 标题那边只负责「推镜」（开始 = 扫描线编译，继续 = 代码区打出关卡名，选关 = 预览放大），
## 场景换过来之后由这里收尾：黑场 →（开始游戏另加一条 CRT 开机亮线）→ 雪花 → 锁相成关卡。
##
## 入口类型由 SaveManager.take_entry_kind() 带过来；空表示不是从标题进来的
## （直接 F6 跑 test.tscn），这时整层直接隐身，不挡画面。

## 雪花停多久、锁相用多久（秒）
const STATIC_HOLD := 0.12
const LOCK_TIME := 0.30
## 开机亮线的展开时长和展开后的停顿（秒）
const POWER_TIME := 0.18
const POWER_HOLD := 0.05

signal finished

@onready var cover: ColorRect = $Cover
@onready var line: ColorRect = $Line
@onready var snow: ColorRect = $Snow


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var kind := SaveManager.take_entry_kind()
	if kind == &"":
		return
	play(kind)


## 播一遍落地过场。kind：&"boot" 开机（开始 / 继续游戏），&"pick" 选关（直接雪花）
func play(kind: StringName) -> void:
	if not is_inside_tree():
		return
	visible = true
	cover.visible = true
	cover.modulate.a = 1.0
	line.visible = false
	line.modulate.a = 1.0
	snow.visible = false
	# 先让黑幕盖住这一帧：换场那一帧底下已经是关卡画面了，不能露出来
	await get_tree().process_frame

	if kind == &"boot":
		await _power_on()

	await _static_and_lock()


## CRT 开机：一条横线从画面中线撑满整块屏幕
func _power_on() -> void:
	line.visible = true
	_set_line(1.0)
	AudioManager.play(AudioManager.Sound.ZoneActivate, -12.0)
	var tween := create_tween()
	tween.tween_method(_set_line, 1.0, size.y * 0.5, POWER_TIME)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	await get_tree().create_timer(POWER_HOLD).timeout


## 雪花铺满 → 停一下 → 噪点淡下去，画面「锁相」。
## 开机那一下的亮线直接化进雪花里（不要先黑一帧，那样像闪了一下）。
func _static_and_lock() -> void:
	# 雪花本身是不透明的深色底，cover 可以撤了
	cover.visible = false
	snow.visible = true
	snow.modulate.a = 1.0
	_set_static(1.0)
	if line.visible:
		var melt := create_tween()
		melt.tween_property(line, "modulate:a", 0.0, 0.12)
		await melt.finished
		line.visible = false
	AudioManager.play(AudioManager.Sound.SnowSwitch, -12.0, randf_range(0.92, 1.08))
	await get_tree().create_timer(STATIC_HOLD).timeout

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_method(_set_static, 1.0, 0.0, LOCK_TIME)
	tween.tween_property(snow, "modulate:a", 0.0, LOCK_TIME)
	await tween.finished

	snow.visible = false
	visible = false
	finished.emit()


## 亮线：以画面中线为轴，半高 1px 就是一条 2px 的横线
func _set_line(half_height: float) -> void:
	line.position = Vector2(0.0, size.y * 0.5 - half_height)
	line.size = Vector2(size.x, half_height * 2.0)


func _set_static(value: float) -> void:
	var material := snow.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("static", clampf(value, 0.0, 1.0))
