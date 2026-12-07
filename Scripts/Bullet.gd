class_name Bullet
extends Area2D

const BURST_SCENE : PackedScene = preload("res://Scene/bullet_burst.tscn")

## 子弹：沿本地 +X 直线飞行，只做表现，不造成任何伤害。
## 撞到物理体（身体 / 地面 / 墙）就炸开并消失；从区域（出口、钥匙、开关这类 Area2D）里
## 穿过去，不会被吃掉。飞满 lifetime 秒也自己回收，关卡里不会越积越多。

@export var speed : float = 540.0
## 秒，飞这么久还没撞到就自己回收
@export var lifetime : float = 1.8
## 不调 launch() 直接摆进场景时的初始朝向
@export var direction : Vector2 = Vector2.RIGHT

var _done : bool = false


func _ready() -> void:
	# 只接 body_entered：区域（Area2D）不算撞到，子弹直接穿过去
	body_entered.connect(_on_body_entered)
	_aim()
	if lifetime > 0.0:
		get_tree().create_timer(lifetime, false).timeout.connect(queue_free)


func _physics_process(delta : float) -> void:
	global_position += direction * speed * delta


## 给生成者调用：dir 是飞行方向
func launch(dir : Vector2) -> void:
	if dir != Vector2.ZERO:
		direction = dir.normalized()
	_aim()


func _aim() -> void:
	if direction != Vector2.ZERO:
		rotation = direction.angle()


## 撞到物理体：在原地炸一下再消失。不广播、不改任何东西的状态
func _on_body_entered(node : Node2D) -> void:
	if _done:
		return
	# 刚出膛时判定框还压着玩家，玩家本身不算撞到
	if node is Player:
		return
	_done = true
	_spawn_burst()
	# 命中和爆开同步，音量比发射低一档，连打时不会糊成一片
	AudioManager.play(AudioManager.Sound.BulletHit, -8.0, randf_range(0.92, 1.08))
	queue_free()


## 爆开的效果挂在子弹所在的同一层，飞到哪炸到哪，换关时跟着关卡一起清掉
func _spawn_burst() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var burst := BURST_SCENE.instantiate() as Node2D
	if burst == null:
		return
	parent.add_child(burst)
	# 落在弹头顶端，而不是子弹中心
	burst.global_position = global_position + direction * 5.0
