class_name KeyPickup
extends Area2D

## 钥匙：玩家碰到就拾取，一关只放一把，不区分编号。
## 拾取后记到 PlayerDataManager.has_key，广播 EventBus.key_picked，然后自己消失。
##
## 类名用 KeyPickup 而不是 Key：Key 是 Godot 的内置枚举（Key.KEY_A 之类），会重名。
##
## 判定区是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。

## 判定区，外部通过 key.collision 访问
@onready var collision : CollisionShape = %KeyCollisionShape
@onready var key_sprite_2d: Sprite2D = %KeySprite2D

var _picked : bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body : Node2D) -> void:
	if _picked or not body is Player:
		return

	_picked = true
	PlayerDataManager.pick_key()
	EventBus.key_picked.emit(self)
	_collect()

## 物理回调里判定区要延迟关；精灵做个缩小消失
func _collect() -> void:
	AudioManager.play(AudioManager.Sound.KeyPick, -4.0)
	collision.set_enabled_deferred(false)

	var tween := create_tween()
	tween.tween_property(key_sprite_2d, "scale", Vector2.ZERO, 0.15)
	tween.parallel().tween_property(key_sprite_2d, "modulate:a", 0.0, 0.15)
	tween.tween_callback(key_sprite_2d.hide)
