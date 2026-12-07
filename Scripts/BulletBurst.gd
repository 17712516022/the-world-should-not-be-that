class_name BulletBurst
extends Sprite2D

## 子弹撞到物理体时的那一记爆开：只是表现，不广播、不结算伤害。
## 形状全在 Shader/BulletBurst.gdshader 里，这里只负责把 progress 从 0 tween 到 1，
## 播完自己 queue_free。由 Bullet._on_body_entered() 在子弹原地生成。

## 从炸开到收干净的时长（秒）
const DURATION := 0.34

## 整体尺寸的随机区间（乘在 icon.svg 128px 的方框上），每发不太一样
@export var burst_scale : Vector2 = Vector2(0.46, 0.54)

var _mat : ShaderMaterial
var _tween : Tween


func _ready() -> void:
	if not material is ShaderMaterial:
		queue_free()
		return

	# 每个爆点各改各的参数，不 duplicate 会互相覆盖
	_mat = (material as ShaderMaterial).duplicate() as ShaderMaterial
	material = _mat
	_mat.set_shader_parameter("seed", randf() * 97.0)
	_mat.set_shader_parameter("progress", 0.0)

	# 转个随机角度、缩一点，同一点连着炸也不会一模一样
	rotation = randf() * TAU
	scale = Vector2.ONE * randf_range(burst_scale.x, burst_scale.y)

	_tween = create_tween()
	_tween.tween_method(_set_progress, 0.0, 1.0, DURATION)
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.finished.connect(queue_free)


func _set_progress(value : float) -> void:
	_mat.set_shader_parameter("progress", value)
