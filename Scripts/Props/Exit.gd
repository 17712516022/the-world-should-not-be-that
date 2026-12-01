class_name Exit extends Area2D

## 出口。
## Area2D 自己负责检测进入，里面实例化 Scene/CollisionShape.tscn 提供判定区域，
## 统一以 collision 暴露。
##
## 形状不由脚本生成：在关卡场景里选中这个物件的 collision 节点，
## 用编辑器的多边形工具手动画即可，脚本不会覆盖你画的点。
##
## 交互：有物体站在判定区域里时按 interact（默认 E），发 EventBus.player_interact，
## 具体反应（进下一关之类）留给接信号的地方。

## 判定区域，外部通过 exit.collision 访问
@onready var collision: CollisionShape = %ExitCollisionShape
@onready var exit_anim_sprite_2d: AnimatedSprite2D = $ExitAnimSprite2D

## 当前站在判定区域里的玩家（地面这类碰撞体压进来不算）
var _bodies: Array[Node2D] = []


func _ready() -> void:
	exit_anim_sprite_2d.play("default")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(_delta: float) -> void:
	if _bodies.is_empty():
		return
	# 焦点在代码编辑器/输入框里时 KeysUnit 会当成没按，写 E 不会把出口点了
	if not KeysUnit.is_just_pressed("interact"):
		return
	for body in _bodies:
		EventBus.player_interact.emit(body, self)


func _on_body_entered(body: Node2D) -> void:
	# 交互只认玩家：出口判定区常常和地面重叠，地面进来不算“站在里面”
	if body is Player and not _bodies.has(body):
		_bodies.append(body)
	EventBus.player_enter_exit.emit(body)


func _on_body_exited(body: Node2D) -> void:
	_bodies.erase(body)
