class_name Wall extends StaticBody2D

## 墙壁。
## 和地面同一套结构：碰撞体来自实例化进来的 Scene/CollisionShape.tscn，
## 统一以 collision 暴露。
##
## 形状不由脚本生成：在关卡场景里选中这个物件的 collision 节点，
## 用编辑器的多边形工具手动画即可，脚本不会覆盖你画的点。

## 碰撞体，外部通过 wall.collision 访问
@onready var collision: CollisionShape = %WallCollisionShape
