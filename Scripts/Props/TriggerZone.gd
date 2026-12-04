class_name TriggerZone
extends Area2D

## 通用触发区域：判定区进出都发 EventBus 信号，自身不做游戏逻辑。
## 信号里带的就是这个节点，关卡逻辑按节点引用或对象名去认它。
##
## 动画只是表现：平时 default，玩家进来播 active，全部离开再回到 default。
##
## 判定区是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。

## 判定区，外部通过 zone.collision 访问
@onready var collision : CollisionShape = %TriggerZoneCollisionShape
@onready var trigger_zone_sprite_2d: AnimatedSprite2D = $TriggerZoneSprite2D

## 判定区里的玩家，用来决定播哪段动画
var _players : Array[Player] = []

func _ready() -> void:
	trigger_zone_sprite_2d.play("default")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body : Node2D) -> void:
	if body is Player and not _players.has(body):
		_players.append(body)
		_play_if_exists("active")
	EventBus.zone_entered.emit(self, body)

func _on_body_exited(body : Node2D) -> void:
	_players.erase(body as Player)
	if _players.is_empty():
		_play_if_exists("default")
	EventBus.zone_exited.emit(self, body)

## 以后换素材时可能缺某一段动画，缺了就保持当前帧
func _play_if_exists(anim : StringName) -> void:
	if trigger_zone_sprite_2d.sprite_frames != null and trigger_zone_sprite_2d.sprite_frames.has_animation(anim):
		trigger_zone_sprite_2d.play(anim)
