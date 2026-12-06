class_name PressurePlate
extends Area2D

## 压力板：判定区里有物理碰撞压着就算 —— 玩家、移动平台、刚体，以及 Wall 这类静态块都算。
## 唯一的例外是地面（Ground）：板子是嵌在地面上摆的，地面本来就一直在判定区里，
## 算进去板子就永远是按下状态。所以用规则把 Wall 的碰撞体挪进判定区，板子会当作被压住。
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

## 地面（Ground）不算，其余物理体都算 —— 包括 Wall 这类 StaticBody2D：
## 规则把墙的碰撞体挪进判定区时，板子要能当作被压住。
## 不要把 Wall 当地板铺在板子下面，那样板子会一直处于按下状态；地板请用 Ground。
func _is_pressable(body : Node) -> bool:
	if body is Ground:
		return false
	return body is PhysicsBody2D

func _refresh(body : Node2D) -> void:
	var next := not _bodies.is_empty()
	if next == pressed:
		return

	pressed = next
	_sprite.position = _sprite_origin + (pressed_offset if pressed else Vector2.ZERO)
	AudioManager.play(AudioManager.Sound.PressurePlateDown if pressed else AudioManager.Sound.PressurePlateUp, -6.0)
	EventBus.pressure_plate_changed.emit(pressed, self, body)
