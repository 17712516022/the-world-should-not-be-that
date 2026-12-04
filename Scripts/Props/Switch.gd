class_name Switch
extends Area2D

## 开关：玩家站在判定区里按 interact（默认 E）切换开 / 关，发 EventBus.switch_toggled。
## 只广播状态，不直接操作别的物件 —— 具体联动由规则或以后接信号的地方决定。
##
## 和其他物件同一套约定：判定区是实例化进来的 Scene/CollisionShape.tscn，
## 统一以 collision 暴露；形状在关卡里手动画，脚本不覆盖。

## 判定区，外部通过 switch.collision 访问
@onready var collision : CollisionShape = %SwitchCollisionShape
@onready var _sprite : Sprite2D = $Sprite2D

## 打开时的颜色；关闭时用场景里配的原色
@export var on_color : Color = Color(1.0, 0.85, 0.25, 1.0)

## 当前状态，外部只读
var is_on : bool = false

var _off_color : Color = Color.WHITE
var _sprite_origin : Vector2 = Vector2.ZERO
## 站在判定区里的玩家（地面这类碰撞体压进来不算）
var _players : Array[Player] = []

func _ready() -> void:
	_off_color = _sprite.modulate
	_sprite_origin = _sprite.position
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(_delta : float) -> void:
	if _players.is_empty():
		return
	# 焦点在代码编辑器/输入框里时 KeysUnit 会当成没按，写 E 不会误触
	if not KeysUnit.is_just_pressed("interact"):
		return
	toggle()

## 切换状态并发信号；以后的机关想直接按也可以调用
func toggle() -> void:
	is_on = not is_on
	_sprite.modulate = on_color if is_on else _off_color
	_sprite.position = _sprite_origin + (Vector2(0.0, -4.0) if is_on else Vector2.ZERO)
	AudioManager.play(AudioManager.Sound.SwitchOn if is_on else AudioManager.Sound.SwitchOff, -4.0)
	EventBus.switch_toggled.emit(is_on, self)

func _on_body_entered(body : Node2D) -> void:
	if body is Player and not _players.has(body):
		_players.append(body)

func _on_body_exited(body : Node2D) -> void:
	_players.erase(body as Player)
