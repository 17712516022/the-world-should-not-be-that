class_name PressureDoor
extends AnimatableBody2D

## 压力门：PressurePlate 的配套物件。默认关着挡路，板子被压住时向上抬起让路，
## 松开后再落回来 —— 和开关 / 开关门是同一套做法，只是触发源换成了压力板。
##
## 不用给关卡写接线脚本：AutoWiring（autoload）在压力板状态变化时找到这扇门并调用 set_pressed。
##   - plate_name 填了压力板的节点名：只认那一块压力板
##   - plate_name 留空：归本关离它最近的那块压力板
## 想手动接也行，直接调 set_pressed() / set_open() / toggle()。
##
## 碰撞体是实例化进来的 Scene/CollisionShape.tscn，统一以 collision 暴露。
## 门只由压力板控制，碰撞体默认 modiferable = false：玩家写的规则里既搜不到它，
## 也改不了它的位置 / 开关。
##
## 抬起 / 落下时碰撞体跟着门体一起走，全程保持生效 —— 门抬到哪就挡到哪，
## 通道是靠门让开的位移空出来的，不去开关碰撞。

## 碰撞体，外部通过 door.collision 访问
@onready var collision : CollisionShape = %PressureDoorCollisionShape

## 打开时相对关着的位置的位移，默认向上一个门高
@export var open_offset : Vector2 = Vector2(0.0, -176.0)
## 开 / 关用时（秒）
@export var duration : float = 0.35
## 进关卡时就是开着的；关卡里正常摆的门口保持 false
@export var starts_open : bool = false
## 压住时是开门还是关门；默认压住就开，改成 false 就是“压住反而关上”的闸门
@export var open_when_pressed : bool = true
## 自动接线用：填压力板的节点名（比如 PressurePlate_1）就只认它；留空则归本关离门最近的压力板
@export var plate_name : StringName = &""

## 开 / 关那一下的声音。压力门比开关门更沉（音高压低、音量略小）
const SOUND_OPEN := AudioManager.Sound.DoorOpen
const SOUND_CLOSE := AudioManager.Sound.DoorClose
const SOUND_DB := -12.0
const SOUND_PITCH := 0.82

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

## 压力板的状态，AutoWiring 直接传进来；open_when_pressed 决定压下是开还是关
func set_pressed(value : bool) -> void:
	set_open(value if open_when_pressed else not value)

## 开 / 关；重复传同一个值不会重来一遍动画，也不会再响一声
func set_open(value : bool) -> void:
	if value == is_open:
		return
	is_open = value
	AudioManager.play(SOUND_OPEN if value else SOUND_CLOSE, SOUND_DB, SOUND_PITCH)

## 方便手动调用
func toggle() -> void:
	set_open(not is_open)

func _physics_process(delta : float) -> void:
	var target : float = 1.0 if is_open else 0.0
	if is_equal_approx(_progress, target):
		return

	_progress = move_toward(_progress, target, delta / maxf(duration, 0.001))
	position = _closed_position + open_offset * _progress
