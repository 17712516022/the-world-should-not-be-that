class_name Hazard
extends Area2D

## 伤害区 / 尖刺：玩家碰到就广播 EventBus.player_hit_hazard，复活由 Player 自己处理。
## 判定区是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。

## 判定区，外部通过 hazard.collision 访问
@onready var collision : CollisionShape = %HazardCollisionShape
@onready var hazard_sprite_2d: AnimatedSprite2D = $HazardSprite2D

func _ready() -> void:
	hazard_sprite_2d.play("default")
	body_entered.connect(_on_body_entered)

func _on_body_entered(body : Node2D) -> void:
	if not body is Player:
		return
	# 刚复活的无敌时间里不重复广播
	if (body as Player).is_invulnerable():
		return
	EventBus.player_hit_hazard.emit(body, self)
