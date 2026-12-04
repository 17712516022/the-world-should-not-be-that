class_name HintSign
extends Area2D

## 提示牌：玩家靠近就显示世界内气泡，离开自动隐藏。
## 同时广播 EventBus.hint_requested，以后要接对话框 / 日志系统直接连这个信号。
##
## 判定区是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。

## 判定区，外部通过 sign.collision 访问
@onready var collision : CollisionShape = %HintSignCollisionShape
@onready var _bubble : PanelContainer = %Bubble
@onready var _label : Label = %Text
@onready var hint_sprite_2d: AnimatedSprite2D = %HintSprite2D

## 提示内容；多行直接在检查器里换行
@export_multiline var text : String = "这里原本应该有一段开发者日志。"

var _players : Array[Player] = []

func _ready() -> void:
	hint_sprite_2d.play("default")
	_label.text = text
	_bubble.hide()
	# 等一帧让 Label 按换行算完高度，再把气泡摆到牌子上面
	_layout_bubble.call_deferred()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body : Node2D) -> void:
	if not body is Player or _players.has(body):
		return

	_players.append(body)
	AudioManager.play(AudioManager.Sound.Hint, -8.0)
	EventBus.hint_requested.emit(text, self)
	_layout_bubble()
	_bubble.show()

func _on_body_exited(body : Node2D) -> void:
	_players.erase(body as Player)
	if _players.is_empty():
		_bubble.hide()

## 气泡按文字实际大小摆在牌子上方，底边贴着牌顶
func _layout_bubble() -> void:
	var min_size := _bubble.get_combined_minimum_size()
	_bubble.size = min_size
	_bubble.position = Vector2(-min_size.x * 0.5, -min_size.y - 70.0)
