class_name LevelDissolveVFX extends ColorRect

## 换关时的方块溶解层：画面按方格一块块吃掉（边缘先碎、往中间收），
## 全黑的那一帧由 LevelFlow 换关卡节点，再从中间往外长回来。
##
## 挂在 Scene/ViewPort/SubViewport.tscn 的最后（DormantVFX 之后），铺满整块子视口面板，
## 所以连刻度尺和三个按钮一起溶解，左边 IDE 不动——状态栏照常显示「第 N 关：xxx」。
##
## 只画不吃鼠标（MOUSE_FILTER_IGNORE）：过场里点到「退出」这类按钮照旧生效；
## 出口的重复交互由 LevelFlow 的 _switching 挡，不靠这层。
##
## 形状和颜色全在 VFX/dissolve_fx.gdshader 里，这里只管两件事：
## 把 progress 从 0 tween 到 1（收关）或从 1 到 0（开新关），以及面板尺寸变了同步 resolution。

const DISSOLVE_SHADER: Shader = preload("res://VFX/dissolve_fx.gdshader")

## 收关 / 开新关的时长（秒）。十三关会连着刷，整段压在半秒左右
const OUT_TIME := 0.6
const IN_TIME := 0.6

## 收关是白噪把画面吃掉，开新关是一记扫过；音高错开一点，来回换关不会像同一段复读
const SOUND_OUT := AudioManager.Sound.DissolveOut
const SOUND_IN := AudioManager.Sound.DissolveIn
const SOUND_DB := -14.0

## 一格多宽（像素）。太小会糊成渐变，太大像贴马赛克，8 和像素美术同档
@export_range(4.0, 64.0, 1.0) var cell_size: float = 8.0:
	set(value):
		cell_size = value
		_sync_resolution()

var _mat: ShaderMaterial
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var mat := ShaderMaterial.new()
	mat.shader = DISSOLVE_SHADER
	material = mat
	_mat = mat

	_sync_resolution()
	# IDE 收起时面板会横向铺满，格子要按新的尺寸重切，不然会拉成长条
	resized.connect(_sync_resolution)
	visible = false


## 收关：从当前画面溶解到全黑。await 这里就等到最后一格翻完
func play_out(duration: float = OUT_TIME) -> void:
	if not is_inside_tree():
		return
	AudioManager.play(SOUND_OUT, SOUND_DB, 0.95)
	_sync_resolution()
	_apply(0.0)
	var tween := _run(0.0, 1.0, duration)
	await tween.finished


## 开新关：从全黑露出已经换好的关卡
func play_in(duration: float = IN_TIME) -> void:
	if not is_inside_tree():
		return
	AudioManager.play(SOUND_IN, SOUND_DB, 1.05)
	_sync_resolution()
	_apply(1.0)
	var tween := _run(1.0, 0.0, duration)
	await tween.finished


func _run(from: float, to: float, duration: float) -> Tween:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_apply, from, to, maxf(duration, 0.01))
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	return _tween


func _apply(value: float) -> void:
	var progress := clampf(value, 0.0, 1.0)
	if _mat != null:
		_mat.set_shader_parameter("progress", progress)
	# progress = 0 时整层全透明，干脆不画
	visible = progress > 0.0001


func _sync_resolution() -> void:
	if _mat == null:
		return
	# 刚 add_child 的那一两帧容器还没排好版，size 是 0：退一层拿父节点的尺寸，
	# 再不行就先按 1x1 顶着（progress 还是 0，这一帧不画），等 resized 再来改
	var res := size
	if res.x < 1.0 or res.y < 1.0:
		var parent := get_parent() as Control
		if parent != null:
			res = parent.size
	_mat.set_shader_parameter("resolution", res.max(Vector2.ONE))
	_mat.set_shader_parameter("cell_size", cell_size)
