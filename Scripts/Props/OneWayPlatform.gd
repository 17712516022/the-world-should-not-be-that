class_name OneWayPlatform
extends StaticBody2D

## 单向平台：默认只能从下往上穿过、从上往下站住。
## 单向开关落在碰撞体原生属性 one_way_collision 上，规则可以写
## OneWay_1.collision.one_way = false 把它改成双向。
##
## 碰撞体是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。

## 碰撞体，外部通过 platform.collision 访问
@onready var collision : CollisionShape = %OneWayPlatformCollisionShape
