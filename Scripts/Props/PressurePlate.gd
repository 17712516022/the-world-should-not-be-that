class_name PressurePlate
extends Area2D

## 压力板：任何“会动的物理物体”压上去都算（玩家、移动平台、刚体），
## 静态地形（Ground / Wall 这类 StaticBody2D）不算，否则板子贴着地面会一直处于按下状态。
## 状态变化发 EventBus.pressure_plate_changed，不直接操作别的物件。
##
## 判定区是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。

## 判定区，外部通过 plate.collision 访问
@onready var collision : CollisionShape = %PressurePlateCollisionShape
## 板面用 TextureRect 平铺地形条带，按下时整块下沉
@onready var _sprite : Control = $Sprite2D

## 按下时精灵下沉的像素
@export var pressed_offset : Vector2 = Vector2(0.0, 5.0)

## 当前是否被压住，外部只读
var pressed : bool = false

var _sprite_origin : Vector2 = Vector2.ZERO
var _bodies : Array[Node2D] = []

func _ready() -> void:
	_sprite_origin = _sprite.position
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body : Node2D) -> void:
	if not _is_pressable(body) or _bodies.has(body):
		return
	_bodies.append(body)
	_refresh(body)

func _on_body_exited(body : Node2D) -> void:
	_bodies.erase(body as Node2D)
	_refresh(body)

## 玩家 / 移动平台 / 刚体算；StaticBody2D 地形不算
## （AnimatableBody2D 是 StaticBody2D 的子类，这里单独放行）
func _is_pressable(body : Node) -> bool:
	return body is CharacterBody2D or body is RigidBody2D or body is AnimatableBody2D

func _refresh(body : Node2D) -> void:
	var next := not _bodies.is_empty()
	if next == pressed:
		return

	pressed = next
	_sprite.position = _sprite_origin + (pressed_offset if pressed else Vector2.ZERO)
	AudioManager.play(AudioManager.Sound.PressurePlateDown if pressed else AudioManager.Sound.PressurePlateUp, -6.0)
	EventBus.pressure_plate_changed.emit(pressed, self, body)
