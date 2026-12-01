class_name TriggerZone
extends Area2D

## 通用触发区域：只有判定区，没有自己的逻辑，进出都发 EventBus 信号。
## 信号里带的就是这个节点，关卡逻辑按节点引用或对象名去认它。
##
## 判定区是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。

## 判定区，外部通过 zone.collision 访问
@onready var collision : CollisionShape = %TriggerZoneCollisionShape
@onready var trigger_zone_sprite_2d: AnimatedSprite2D = $TriggerZoneSprite2D

func _ready() -> void:
	trigger_zone_sprite_2d.play("default")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body : Node2D) -> void:
	EventBus.zone_entered.emit(self, body)

func _on_body_exited(body : Node2D) -> void:
	EventBus.zone_exited.emit(self, body)
