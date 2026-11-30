class_name Exit extends Area2D

## 出口。
## Area2D 自己负责检测进入，里面实例化 Scene/CollisionShape.tscn 提供判定区域，
## 统一以 collision 暴露。
##
## 形状不由脚本生成：在关卡场景里选中这个物件的 collision 节点，
## 用编辑器的多边形工具手动画即可，脚本不会覆盖你画的点。

## 判定区域，外部通过 exit.collision 访问
@onready var collision: CollisionShape = %ExitCollisionShape

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	EventBus.player_enter_exit.emit(body)
