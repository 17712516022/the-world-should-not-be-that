extends Node2D

## 标题右侧小视口里那个一直往右跑的角色。
## 不做物理：只是按速度平移精灵，跑出视口右边就从左边重新进来，
## 中途会穿过传送门，循环看起来像“又一次跑向出口”。

@export var speed : float = 96.0
## 从左边框外开始，避免在画面里凭空出现
@export var start_x : float = -72.0
## 右边多跑出去一点再回环，保证整个身体先离开画面
@export var exit_margin : float = 72.0

@onready var sprite : AnimatedSprite2D = $Sprite

var _end_x : float = 900.0


func _ready() -> void:
	position.x = start_x
	_update_bounds()
	get_viewport().size_changed.connect(_update_bounds)
	sprite.play(&"Walk")


func _update_bounds() -> void:
	_end_x = get_viewport_rect().size.x + exit_margin


func _process(delta : float) -> void:
	position.x += speed * delta
	if position.x > _end_x:
		position.x = start_x
