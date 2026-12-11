class_name SwitchDoor
extends AnimatableBody2D

## 开关门：Switch 的配套物件。默认关着挡路，收到开关信号后向上抬起让路。
##
## 不用给关卡写接线脚本：AutoWiring（autoload）会在开关切换时找到这个门并调用 set_open。
##   - switch_name 填了开关的节点名：只认那一个开关
##   - switch_name 留空：归本关离它最近的那个开关
## 想手动接也行，直接调 set_open() / toggle()。
##
## 碰撞体是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。
## 门只由开关控制，碰撞体默认 modiferable = false：玩家写的规则里既搜不到它，
## 也改不了它的位置 / 开关。
##
## 抬起 / 落下时碰撞体跟着门体一起走，全程保持生效 —— 门抬到哪就挡到哪，
## 通道是靠门让开的位移空出来的，不去开关碰撞。

## 碰撞体，外部通过 door.collision 访问
@onready var collision : CollisionShape = %SwitchDoorCollisionShape

## 打开时相对关着的位置的位移，默认向上一个门高
@export var open_offset : Vector2 = Vector2(0.0, -176.0)
## 开 / 关用时（秒）
@export var duration : float = 0.35
## 进关卡时就是开着的；关卡里正常摆的门口保持 false
@export var starts_open : bool = false
## 自动接线用：填开关的节点名（比如 Switch_1）就只认它；留空则归本关离门最近的开关
@export var switch_name : StringName = &""

## 开 / 关那一下的声音。三扇门共用一套机械门声，靠音高区分：开关门用标准音高
const SOUND_OPEN := AudioManager.Sound.DoorOpen
const SOUND_CLOSE := AudioManager.Sound.DoorClose
const SOUND_DB := -10.0
const SOUND_PITCH := 1.0

## 当前是否打开，外部只读
var is_open : bool = false

var _closed_position : Vector2 = Vector2.ZERO
## 0 是关到底，1 是全开
var _progress : float = 0.0

func _ready() -> void:
	_closed_position = position
	# 位移走物理帧，站在门上 / 门边的角色才会被正确推开或带着走
	sync_to_physics = true
	_progress = 1.0 if starts_open else 0.0
	is_open = starts_open
	position = _closed_position + open_offset * _progress

## 开 / 关，开关信号里的 is_on 直接传进来；重复传同一个值不会重来一遍动画，也不会再响一声
func set_open(value : bool) -> void:
	if value == is_open:
		return
	is_open = value
	AudioManager.play(SOUND_OPEN if value else SOUND_CLOSE, SOUND_DB, SOUND_PITCH)

## 方便多个开关 / 直接调用
func toggle() -> void:
	set_open(not is_open)

func _physics_process(delta : float) -> void:
	var target : float = 1.0 if is_open else 0.0
	if is_equal_approx(_progress, target):
		return

	_progress = move_toward(_progress, target, delta / maxf(duration, 0.001))
	position = _closed_position + open_offset * _progress
