class_name CollisionPeekVFX extends ColorRect

## 「显示碰撞」按下时的那一下闪光：一层铺满子视口的加色叠加（VFX/collision_peek_fx.gdshader），
## 点下去整屏亮一瞬，然后淡掉。
##
## 真正「亮出碰撞体、再慢慢消失」的是 CollisionShape 那边：EventBus.peek_strength 的包络
## 让碰撞体起手过曝、再在 4 秒里逐渐熄灭。这一层只负责开头那一下闪，
## 等于给按下加了个「电源通了」的反馈。
##
## 挂一份在 Scene/ViewPort/SubViewport.tscn 里，排在 ViewportFrame 之后、UI 之前：
## 盖住游戏画面，但不盖住左上角那几个 HUD 按钮，切探针的时候按钮还能点。
##
## 两条信号分开听：
##   - collision_display_changed → 亮 / 灭这一层；
##   - peek_expired → 探针自己跑满时间，补一声「断电」。换关时中途收掉不会响。

const PEEK_SHADER: Shader = preload("res://VFX/collision_peek_fx.gdshader")

## 掉电音效；亮起那一声在 CollisionToggle 里和按钮一起出
const SOUND_POWER_DOWN := AudioManager.Sound.CollisionPeekEnd
const SOUND_POWER_DOWN_DB := -16.0

## 闪光占多长时间（秒）。着色器里是 pow(1-t, 10)，真正的亮只集中在前一小段
const FLASH_TIME := 0.18

## 闪光强度，检查器里调
@export_range(0.0, 3.0, 0.05) var flash_strength: float = 0.8

var _mat: ShaderMaterial
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var mat := ShaderMaterial.new()
	mat.shader = PEEK_SHADER
	material = mat
	_mat = mat

	_push_settings()

	visible = false
	EventBus.collision_display_changed.connect(_on_display_changed)
	EventBus.peek_expired.connect(_on_peek_expired)


func _on_display_changed(showing: bool) -> void:
	if showing:
		_flash()
	else:
		_stop()


func _on_peek_expired() -> void:
	AudioManager.play(SOUND_POWER_DOWN, SOUND_POWER_DOWN_DB)


## 闪一下：progress 从 0 推到 1，FLASH_TIME 之后这层就完全透明了
func _flash() -> void:
	_kill_tween()
	visible = true
	_push_settings()
	_apply(0.0)

	_tween = create_tween()
	_tween.tween_method(_apply, 0.0, 1.0, FLASH_TIME)
	_tween.set_trans(Tween.TRANS_LINEAR)
	# 闪完就藏起来，省得每帧还画一层全透明的全屏矩形
	_tween.finished.connect(_on_flash_done)


## 自己放完：tween 已经结束，不能再 kill，直接松开引用并藏起来
func _on_flash_done() -> void:
	_tween = null
	visible = false


## 被探针结束（或换关）中断：收干净
func _stop() -> void:
	_kill_tween()
	_apply(1.0)
	visible = false


func _apply(value: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("progress", clampf(value, 0.0, 1.0))


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _push_settings() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("flash_strength", flash_strength)
