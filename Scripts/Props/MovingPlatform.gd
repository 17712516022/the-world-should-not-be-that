class_name MovingPlatform
extends AnimatableBody2D

## 移动平台：从场景里摆的位置出发，沿 travel 往返移动，duration 是单程秒数。
## AnimatableBody2D 会把位移同步给物理，玩家站在上面会被带着走。
##
## 碰撞体仍然是实例化进来的 CollisionShape，规则可以单独改它的位置 / 大小，
## 和平台自身的往返移动互不干扰（父节点在动，碰撞体在父节点里的偏移保持不变）。

## 碰撞体，外部通过 platform.collision 访问
@onready var collision : CollisionShape = %MovingPlatformCollisionShape

## 单程位移（相对场景里摆的位置），比如 (300, 0) 就是向右 300 像素
@export var travel : Vector2 = Vector2(300.0, 0.0)
## 单程用时（秒）
@export var duration : float = 2.0
## 两端缓动，起步和到站慢一点
@export var ease_motion : bool = true
## 是否在移动；开关 / 压力板这类信号接起来时用 set_moving() 改
@export var moving : bool = true

var _origin : Vector2 = Vector2.ZERO
## 0 是起点，1 是 travel 的终点
var _t : float = 0.0
var _direction : float = 1.0

func _ready() -> void:
	_origin = position
	# 位移走物理帧，平台上的角色才会被正确带着走
	sync_to_physics = true

## 启停移动，暂停时停在当前位置（_t 保留，恢复后接着走）
func set_moving(on : bool) -> void:
	moving = on

func _physics_process(delta : float) -> void:
	if not moving or duration <= 0.0:
		return

	_t += delta / duration * _direction
	if _t >= 1.0:
		_t = 1.0
		_direction = -1.0
	elif _t <= 0.0:
		_t = 0.0
		_direction = 1.0

	var k : float = smoothstep(0.0, 1.0, _t) if ease_motion else _t
	position = _origin + travel * k
